# Local chat attachment Storage API test

This is a manual integration procedure for a **disposable local Supabase
project only**. Never run it against production. The pgTAP suite intentionally
does not insert or delete `storage.objects` rows: Supabase documents those rows
as Storage-managed metadata that must be changed through the Storage API.
Consequently, pgTAP alone cannot prove that a real object upload/download/delete
obeys Storage RLS.

## Review status and test layers

The revised local proposal removes participant DELETE access and adds
restrictive guards for SELECT, INSERT, UPDATE, and DELETE. The SELECT guard
requires a linked file message in the same room and verifies that the requesting
user is a room participant. The restrictive guards also constrain access that
could otherwise be granted by another permissive `storage.objects` policy.
The SQL and this procedure remain review-only; do not apply them to staging or
production.

Keep the verification layers distinct:

1. **pgTAP** verifies database constraints, RPC privileges, and SQL behavior.
   The attachment and permission suites have `plan(26)` and `plan(36)`
   respectively. Policy-catalog assertions do not prove Storage API behavior.
2. **Storage API integration** uses actual local uploads, downloads, signed
   URLs, and denied deletes. This verifies Storage RLS behavior but not a future
   privileged cleanup worker.
3. **Concurrency integration** uses two separate local authenticated sessions
   and a test-only barrier to overlap attachment creation with a client DELETE
   attempt. It verifies the client cannot create the dangling-reference race.
4. **Content validation** needs actual byte fixtures and a future trusted
   server-side validator/scanner. Current metadata checks and Flutter signature
   checks do not prove that file contents are safe.

## Prerequisites

1. Start a disposable local Supabase stack and apply the original schema,
   `20261127121431_chat_rpc_permissions_realtime.sql`, then the local attachment
   proposal, in that order. Do not apply the proposal to staging or production.
2. Create three local authenticated users: participant A, participant B, and
   outsider. Create one approved listing owned by B, then use participant A's
   JWT to open a room through `public.open_chat_room`.
3. Use only the local API URL, local publishable/anon key, and those test-user
   access tokens. Do not use a service-role key.
4. Prepare a small valid PDF in a temporary local file. Set the following
   shell variables to local values:

   ```text
   LOCAL_URL
   LOCAL_ANON_KEY
   PARTICIPANT_A_JWT
   PARTICIPANT_B_JWT
   OUTSIDER_JWT
   ROOM_ID
   PARTICIPANT_A_ID
   ```

## Assertions

1. **Participant upload and message persistence**
   - As participant A, upload the PDF with `Content-Type: application/pdf`,
     `x-upsert: false`, and object path
     `{ROOM_ID}/{PARTICIPANT_A_ID}/{random-uuid}.pdf` to
     `POST {LOCAL_URL}/storage/v1/object/chat-attachments/{object-path}`.
   - Call
     `POST {LOCAL_URL}/rest/v1/rpc/send_chat_attachment_message` as participant
     A with `p_room_id`, `p_message`, `p_storage_path`, `p_attachment_name`,
     `p_content_type: application/pdf`, and `p_size_bytes` equal to the exact
     uploaded byte count.
   - Assert the RPC returns a message UUID. Query `chat_messages` as participant
     A and assert the stored `sender_id`, `room_id`, `message_type = 'file'`,
     `attachment_path`, `attachment_name`, `attachment_content_type`,
     `attachment_size_bytes`, and non-null `created_at`. Query the room and
     assert its `last_message_at` equals that message's `created_at`.
2. **Uploader path restrictions**
   - As participant A, attempt the valid upload under
     `{ROOM_ID}/{PARTICIPANT_B_ID}/{random-uuid}.pdf`. Assert it is rejected
     because the uploader directory does not match A's auth UID.
   - As the outsider, attempt an upload under an outsider-owned path in
     `{ROOM_ID}`. Assert it is rejected because the outsider is not a room
     participant.
3. **Unlinked objects are unreadable**
   - As participant A, upload a second PDF but do not call the attachment RPC.
   - As participant B and then participant A, attempt to list the object,
     create a signed URL, and download it. Assert all reads are denied. A
     successful upload alone does not grant read access before message linking.
4. **Linked and existing messages remain readable**
   - After linking the first upload through the RPC, as participant B create a
     300-second signed URL (the app's current TTL) and download it. Assert the
     message row and attachment metadata remain readable through the normal chat
     API.
   - As the outsider, attempt to list, sign, and download that path. Assert
     access is denied.
5. **Client deletion is denied for linked and unlinked objects**
   - As participant A, issue Storage API DELETE requests for both objects.
     Also try as participant B against the linked object.
   - Do not rely on response status alone: RLS may return a success-shaped
     response for a filtered delete. For the linked object, participant B must
     still be able to create a fresh signed URL and download it. For the
     unlinked object, retry an upload to the same path with `x-upsert: false`;
     assert it is still present (the duplicate upload is rejected).
   - No participant deletion or automatic orphan cleanup is implemented.
     Keep unlinked uploads until a separately reviewed cleanup mechanism exists.
5. **Metadata mismatch is rejected**
   - As participant A, attempt to upload a `.pdf` path with
     `Content-Type: text/plain`. Assert the Storage API rejects the upload.
   - Call the attachment RPC for a `.pdf` object while supplying a `.txt`
     attachment name and `text/plain`, or supply a MIME type that does not
     correspond to the extension. Assert the RPC rejects it and inserts no
     message.
6. **Bucket size limit**
   - Attempt to upload an allowed-MIME file larger than 20 MiB as participant A.
     Assert the Storage API rejects it; the SQL RPC's oversized metadata case is
     also covered by pgTAP.

## Deterministic two-session concurrency test

Run only against a disposable local Supabase stack. Add a test-only
`BEFORE INSERT` trigger on `public.chat_messages` for `message_type = 'file'`.
The trigger acquires then releases one fixed advisory-lock key. A local
controller SQL session first holds that session-level advisory lock; when the
trigger waits for it, the RPC is paused after object verification and before
message insertion. Poll `pg_stat_activity`/`pg_locks` to confirm the RPC is
waiting on that advisory lock before continuing. Drop the test-only trigger and
function and release the lock after each run. Do not add these objects to the
proposal or production schema.

1. Session A (participant A) starts
   `send_chat_attachment_message` for an already uploaded, unlinked object and
   waits at the held advisory lock.
2. While A is paused, session B (participant B) sends a Storage API DELETE for
   the same object. Assert the object is not deleted; do not rely on the HTTP
   status alone.
3. Release the lock from the controller SQL session. Assert A's RPC commits a
   file message and participant B can create a signed URL and download the
   same object.
4. Repeat with the DELETE attempt made before starting A's RPC. Assert the
   object remains and the send RPC succeeds.

These orderings verify that neither concurrent nor preceding **client** deletes
can race message creation. A future trusted cleanup worker will need a separate
shared lifecycle/claim design and its own two-order concurrency test before it
is enabled. No cleanup worker exists in this proposal.

## Content-validation test strategy

The Storage policy and RPC check allowed MIME metadata, matching path and
filename extensions, and a 20 MiB limit. Flutter also checks several byte
signatures. These checks differ from inspecting content: MIME metadata and
extensions are caller supplied, and direct API callers bypass Flutter checks.
They do not prove a PDF, image, or Office file is structurally valid or benign.

A future server-side flow should upload into private quarantine, inspect actual
bytes and format structure for the existing PDF, DOC/DOCX, XLS/XLSX, CSV/TXT,
JPEG/PNG/WebP types, and only then mark the attachment readable/linkable.
Choose and review a malware-scanning service separately; this proposal adds no
scanning dependency. Keep failures quarantined or inaccessible, and test valid
fixtures, spoofed MIME/extensions, malformed/truncated files, size boundaries,
and a harmless scanner test fixture. No server-side content validation or
malware scan is implemented or verified here.

Run the pgTAP files separately in the disposable local database. Use a throwaway
local project so cleanup can remove the test room and objects through supported
APIs or discard the project; do not clean up Storage by editing
`storage.objects` directly.
