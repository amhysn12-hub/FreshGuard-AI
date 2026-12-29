# Architecture

```mermaid
flowchart LR
  A[Android trader A] --> G[Local HTTPS gateway]
  B[Android trader B] --> G
  E[Android emulator] --> F[FastAPI on loopback]
  G --> F
  F <--> P[(PostgreSQL)]
  F --> Q[Scheduler and monitoring queue]
  Q <--> P
  Q <-->|JSON over standard streams| W[Python AI bridge]
  W --> M[Dynamic banana scene or MP4 replay]
  M --> S[Instance segmentation]
  S --> C[Per-fruit classification]
  C --> T[Banana thermal simulation]
  C --> V[Apple inspection policy]
  T --> W
  V --> W
  Q --> I[Local monitoring frames]
  I --> F
```

## One shipment from offer to report

1. A seller publishes an export offer. A second trader confirms an import request. The server owns the request and seller decision. The mobile client keeps only drafts in memory.
2. The seller reviews the requesting trader in Notifications. Accepting a request creates the shared shipment and resolves competing requests. The seller can dispatch before scheduled departure. The buyer confirms delivery.
3. A participant starts monitoring on an in-transit supported shipment. The API returns the existing session on repeated starts. The worker receives the server-selected product and shipment number.
4. Each observation carries counts and a JPEG. The API stores readings, monitoring events, optional cooling decisions and frame references. Both participants can request the timeline and report through protected routes.
5. The app refreshes views through HTTP. The [session synchronizer](../../frontend/lib/src/core/session_sync.dart) specifies 5 seconds for notifications and 15 seconds for the market. Clients may display adjacent readings between refreshes.

## Deployment boundaries

The Android emulator reaches the host using 10.0.2.2. Real devices discover freshguard.local on port 8443 through the local gateway, with a beacon and QR recovery path. The database stays on the host. Training notebooks are outside the request path.

[Data model](../database) · [API operations](../api) · [Worker bridge](../../ai/worker/bridge.py) · [Queue consumer](../../backend/app/monitor_worker.py) · [Evidence](../scientific)
