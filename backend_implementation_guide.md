# Backend Implementation Specification Guide

This document defines the backend architecture, database schemas, real-time protocols, and REST API structures for the application. The system leverages a hybrid architecture combining **Supabase (PostgreSQL, Auth, Realtime)** for core shipping services/user management, and a **high-performance Web server (Go/NodeJS)** for real-time collaboration, bulk campaigns, and chunked file uploads.

---

## 1. Core Services Architecture (Supabase / PostgreSQL)

Supabase handles user profiles, driver onboarding (KYC), vehicle records, booking price calculations, and real-time messaging.

### 1.1 Database Schema Definition

#### `profiles` Table
Stores basic user profiles, extending Supabase's native `auth.users` authentication records.
```sql
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    date_of_birth DATE NULL,
    mobile_number VARCHAR(15) NULL,
    email_address TEXT NULL,
    role TEXT DEFAULT 'customer' CHECK (role IN ('customer', 'driver', 'admin', 'fleet')),
    is_verified BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);
```

#### `driver_details` Table
Stores KYC documents and application statuses for driver onboarding.
```sql
CREATE TABLE public.driver_details (
    id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
    license_number TEXT NULL,
    aadhaar_number TEXT NULL,
    license_url TEXT NULL,
    aadhaar_url TEXT NULL,
    kyc_status TEXT DEFAULT 'pending' CHECK (kyc_status IN ('pending', 'approved', 'rejected')),
    rejection_reason TEXT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);
```

#### `vehicles` Table
Holds registration info for trucks and three-wheelers in the fleet.
```sql
CREATE TABLE public.vehicles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vehicle_type TEXT NOT NULL, -- e.g., '3 Wheeler', 'Tata Ace', 'Pickup'
    registration_number VARCHAR(20) UNIQUE NOT NULL,
    is_verified BOOLEAN DEFAULT FALSE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);
```

#### `chat_messages` Table
Facilitates real-time messaging between customers and drivers regarding ongoing bookings.
```sql
CREATE TABLE public.chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID NOT NULL, -- References bookings table (not shown)
    sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    message TEXT NOT NULL,
    type TEXT DEFAULT 'text' CHECK (type IN ('text', 'voice', 'image')),
    attachment_url TEXT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);
```

---

### 1.2 Remote Procedure Calls (RPC)

#### `compute_price` Function
Calculates pricing estimates in **paise** (to avoid floating-point errors) based on distance (meters) and vehicle type.
*   **Parameters:**
    *   `distance_meters` (DOUBLE PRECISION)
    *   `vehicle_type` (TEXT)
*   **Returns:** `INT` (Price in Paise, e.g., 25000 = ₹250.00)
*   **SQL Definition:**
    ```sql
    CREATE OR REPLACE FUNCTION public.compute_price(distance_meters DOUBLE PRECISION, vehicle_type TEXT)
    RETURNS INT AS $$
    DECLARE
        base_fare INT; -- in paise
        per_meter_rate INT; -- in paise per meter
        distance_km DOUBLE PRECISION;
    BEGIN
        distance_km := distance_meters / 1000.0;
        
        CASE vehicle_type
            WHEN '3 Wheeler' THEN
                base_fare := 5000;      -- ₹50.00
                per_meter_rate := 15;   -- ₹15.00/km -> 0.015 paise/meter
            WHEN 'Tata Ace' THEN
                base_fare := 8000;      -- ₹80.00
                per_meter_rate := 20;   -- ₹20.00/km -> 0.020 paise/meter
            WHEN 'Pickup' THEN
                base_fare := 12000;     -- ₹120.00
                per_meter_rate := 25;   -- ₹25.00/km -> 0.025 paise/meter
            ELSE
                base_fare := 6000;
                per_meter_rate := 18;
        END CASE;

        RETURN base_fare + ROUND(distance_meters * (per_meter_rate / 1000.0));
    END;
    $$ LANGUAGE plpgsql SECURITY DEFINER;
    ```

#### `is_admin` Function
Enforces administrative route protection based on user database roles.
*   **Parameters:** None
*   **Returns:** `BOOLEAN`
*   **SQL Definition:**
    ```sql
    CREATE OR REPLACE FUNCTION public.is_admin()
    RETURNS BOOLEAN AS $$
    BEGIN
        RETURN EXISTS (
            SELECT 1 FROM public.profiles
            WHERE id = auth.uid() AND role = 'admin'
        );
    END;
    $$ LANGUAGE plpgsql SECURITY DEFINER;
    ```

---

## 2. Real-Time Collaboration & Sync Protocol (WebSockets)

A stateful WebSocket server serves collaborative canvas/email-template designers.

### 2.1 Connection Hook
Clients connect via:
`ws://localhost:5001/ws/collab/{templateId}?userId={userId}&displayName={displayName}`

### 2.2 Protocol Messages (JSON Schema)

#### Server-to-Client (Downlink)

1.  **`welcome` Message**
    Emitted immediately after connection. Initializes the client session with the server's tracking sequence and active collaborators.
    ```json
    {
      "type": "welcome",
      "serverSeq": 42,
      "collaborators": [
        { "id": "user-abc", "displayName": "Alice", "colorIndex": 1 }
      ]
    }
    ```
2.  **`op` (Operational Update)**
    Propagates template updates from other editors.
    ```json
    {
      "type": "op",
      "serverSeq": 43,
      "ops": [
        { "action": "updateNode", "nodeId": "btn-1", "properties": { "color": "#ff0000" } }
      ]
    }
    ```
3.  **`cursor` Position**
    Updates remote pointer locations dynamically.
    ```json
    {
      "type": "cursor",
      "actorId": "user-abc",
      "displayName": "Alice",
      "colorIndex": 1,
      "nodeId": "btn-1",
      "fieldPath": "styles.color"
    }
    ```
4.  **`join` / `leave` (Presence)**
    Notifies client of state changes in the collaboration pool.
    ```json
    { "type": "join", "actorId": "user-xyz", "displayName": "Bob", "colorIndex": 2 }
    { "type": "leave", "actorId": "user-xyz" }
    ```

#### Client-to-Server (Uplink)

1.  **`heartbeat`** (Every 10 seconds to maintain connection health)
    ```json
    { "type": "heartbeat" }
    ```
2.  **`op` (Operational Changes)**
    ```json
    {
      "type": "op",
      "baseRev": 42,
      "ops": [
        { "action": "updateNode", "nodeId": "btn-1", "properties": { "color": "#00ff00" } }
      ]
    }
    ```
3.  **`cursor`**
    ```json
    {
      "type": "cursor",
      "nodeId": "btn-1",
      "fieldPath": "styles.color"
    }
    ```

---

## 3. Custom Web Server REST API Endpoints

### 3.1 Authentication & User Operations

*   `POST /api/auth/login` - User sign-in with email/password.
*   `POST /api/auth/signup` - Registers new accounts.
*   `POST /api/auth/refresh` - Refreshes JWT tokens.
*   `POST /api/auth/update-profile` - Modifies metadata (names, options).
*   `POST /api/users/sendotp` - Dispatches an SMS/Email OTP verification code.
*   `POST /api/users/verifyotp` - Verifies OTP correctness.
*   `POST /api/users/forgotPassword` - Initiates password recovery process.

### 3.2 Contacts & Marketing Systems

*   `POST /api/marketing/contacts/upsert` - Adds or updates specific customer info records.
*   `POST /api/marketing/contacts/search` - Searches/queries marketing lists.
*   `GET /api/marketing/contacts/list` - Fetches contact groups/lists.
*   `POST /api/marketing/contacts/list/upsert` - Creates or edits specific mailing/contact categories.
*   `POST /api/marketing/contacts/list/member/upsert/bulk` - Modifies bulk members inside groups.

### 3.3 Campaign & Template Storage

*   `GET /api/campaigns` - Returns list of marketing campaigns.
*   `POST /api/campaigns/upsert` - Creates/modifies campaign settings.
*   `GET /api/campaigns/{campaignId}` - Fetches a single campaign instance.
*   `POST /api/campaigns/{campaignId}/schedule` - Schedules the campaign launch time.
*   `POST /api/campaigns/template/master` - Submits a master template layout.
*   `GET /api/campaigns/template/master` - Lists template blueprints.
*   `GET /api/campaigns/template/master/{id}` - Details of a master layout.
*   `GET /api/campaigns/template/link/{id}` - Details of linked email layout.
*   `POST /api/campaigns/template/link/{campaignId}/{templateId}` - Hooks template layout to campaign.

---

## 4. Chunked and Resumable File Upload Subsystem

For uploading large attachments (images, PDFs, videos) reliably, the system uses a progressive chunking protocol. Chunks are sized at **512 KB** (`1024 * 512` bytes) and uploaded sequentially.

### 4.1 Sequence Diagram

```mermaid
sequenceDiagram
    participant Client
    participant Server

    Client->>Server: POST /api/Attachments/initiate (Metadata: filename, size, tempPath, uuid)
    Server-->>Client: Returns JSON { uploadId, presignedUrl, maxFileSizeBytes }

    Note over Client,Server: Client splits file into 512KB chunks
    loop For Each Chunk
        Client->>Server: POST /api/Attachments/chunks (Multipart: uploadId, chunkNumber, totalChunks, chunkBytes)
        Server-->>Client: HTTP 200/201 (Acknowledged)
    end

    Client->>Server: POST /api/Attachments/finalize (uploadId, fileName, mimeType, totalChunks)
    Server-->>Client: Returns JSON completion receipt & public asset URL
```

### 4.2 API Specifications

#### 1. Initiate Upload
*   **Method / Route:** `POST /api/Attachments/initiate`
*   **Request JSON Payload:**
    ```json
    {
      "fileName": "kyc_license_front.png",
      "totalSize": 1048576,
      "tempFilePath": "/cache/file_picker/kyc_license_front.png",
      "uploadId": "d3b07384-d113-4ec2-a5d7-e008cd28148b"
    }
    ```
*   **Response JSON Payload (HTTP 200):**
    ```json
    {
      "uploadId": "d3b07384-d113-4ec2-a5d7-e008cd28148b",
      "presignedUrl": "https://s3.amazonaws.com/speedoexpress-temp/d3b07384...",
      "maxFileSizeBytes": 104857600,
      "expiresAt": "2026-06-07T20:52:00Z"
    }
    ```

#### 2. Send Chunk
*   **Method / Route:** `POST /api/Attachments/chunks`
*   **Headers:**
    *   `Content-Type: multipart/form-data`
    *   `Authorization: Bearer <AccessToken>`
*   **Body Fields:**
    *   `uploadId` (String): The generated UUID.
    *   `chunkNumber` (Integer, 0-indexed): Current chunk index.
    *   `totalChunks` (Integer): Total chunks in transmission.
    *   `fileName` (String): Raw name of target file.
    *   `chunk` (File Binary stream): Raw sub-file bytes.
*   **Response (HTTP 200 / 201):**
    ```json
    {
      "success": true,
      "chunkNumber": 0
    }
    ```

#### 3. Finalize Upload
*   **Method / Route:** `POST /api/Attachments/finalize`
*   **Request JSON Payload:**
    ```json
    {
      "uploadId": "d3b07384-d113-4ec2-a5d7-e008cd28148b",
      "fileName": "kyc_license_front.png",
      "mimeType": "image/png",
      "totalChunks": 2
    }
    ```
*   **Response JSON Payload (HTTP 200):**
    ```json
    {
      "success": true,
      "assetUrl": "https://adkfyogrisbikqkyxpas.supabase.co/storage/v1/object/public/kyc-documents/d3b07384-d113-4ec2-a5d7-e008cd28148b.png"
    }
    ```
