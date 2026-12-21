# Game Server with Serverless Proximity Voice Chat (Demo Project)

> **Demo project.** This repository is for learning and demonstration. Review the security and cost settings before using it for anything beyond a small group of players.

Terraform infrastructure for a Minecraft (NeoForge) server on EC2 with **proximity voice chat**. The voice backend is serverless: API Gateway WebSockets, Lambda (Python 3.12, arm64) and DynamoDB, plus an optional EventBridge + S3 pipeline for archiving audio.

## Architecture

```
Game client (voice mod)
        │  wss:// + x-api-key
        ▼
API Gateway (WebSocket API)
  ├─ $connect     ─► authorizer (API key in SSM) ─► connect ─► DynamoDB (connections, TTL)
  ├─ $disconnect  ─► disconnect
  └─ sendaudio / $default ─► message
                       ├─ ping         ─► pong
                       ├─ updatestate  ─► saves roomId / position / dimension
                       └─ sendaudio    ─► direct broadcast to listeners
                                          (same room + within MAX_VOICE_DISTANCE)
                                          └─ optional: EventBridge ─► process_audio ─► S3
                                                                    ─► validate_audio

EC2 (Amazon Linux 2023, Corretto 21, t4g)  ─ optional, managed through SSM
CloudWatch dashboard + alarms, SQS DLQ for failed EventBridge deliveries
```

## Key features

| Feature | How it works | Setting |
|---|---|---|
| Authentication | Lambda REQUEST authorizer compares `x-api-key` (header or query string) against a SecureString in SSM, cached for 5 min, using `hmac.compare_digest` | `enable_custom_authorizer` (default `true`) |
| Direct broadcast | `message` Lambda sends audio straight to listeners with `post_to_connection` | `enable_direct_broadcast` (default `true`) |
| Audio archival | Publishes each packet to EventBridge → S3 (7-day lifecycle, SSE-S3/AES256). Off by default to avoid per-packet cost | `enable_audio_archival` (default `false`) |
| Room isolation | `room` / `roomId` / `server` query param or `x-room-id` header; players only hear their own room | — |
| 3D proximity | Players send `updatestate` with `position` and `dimension`; listeners farther than the limit or in another dimension are skipped | `max_voice_distance` (default `64`, `0` = global) |
| Connection cache | Warm `message` Lambdas cache the connection list for a few seconds instead of scanning DynamoDB on every packet | `CONNECTIONS_CACHE_TTL_SECONDS` (default `3`) |
| Stale connections | DynamoDB TTL + deletion on `GoneException` | — |
| Idle shutdown | systemd timer checks players every 15 min; after 30 min empty it backs up the world to S3 and powers off | — |
| Voice-only mode | Skips VPC, security groups and EC2 | `enable_ec2_server = false` |
| Echo mode | Sends your own audio back to you, for testing alone | `enable_echo_mode` (default `false`) |

## WebSocket messages

Connect:

```
wss://<api-id>.execute-api.<region>.amazonaws.com/<stage>?room=my-server
x-api-key: <key>          # or ?x-api-key=<key> for browser clients
```

Update player state:

```json
{ "action": "updatestate", "roomId": "my-server", "position": { "x": 120, "y": 64, "z": -30 }, "dimension": "minecraft:overworld" }
```

Send audio (base64, max 128 KB decoded):

```json
{ "action": "sendaudio", "data": "<base64>", "author": "Steve", "codec": "pcm",
  "position": { "x": 120, "y": 64, "z": -30 }, "dimension": "minecraft:overworld" }
```

Listeners receive:

```json
{ "action": "audio", "data": { "audio": "<base64>", "author": "Steve", "timestamp": "...", "codec": "pcm", "status": "VALIDATED", "position": { "x": 120, "y": 64, "z": -30 } } }
```

Health check: `{ "action": "ping" }` → `{ "action": "pong", ... }`

## Repository layout

```
functions/        Lambda handlers (authorizer, connect, disconnect, message, process_audio, validate_audio)
modules/          Terraform modules: vpc, security_groups, ec2, cognito, lambda, api_gateway,
                  eventbridge, ssm, iam, monitoring
tests/            Unit tests for the Lambda handlers (unittest + mocks)
scripts/          test_voice_client.py — local in-memory simulation of the pipeline
.github/          PR checks workflow and deployment scripts
```

## Deploy

Prerequisites: Terraform ≥ 1.12, AWS CLI, an S3 bucket + DynamoDB table for remote state, and (if `enable_ec2_server = true`) an EC2 key pair name stored in SSM at `/gameserver/ec2/key_pair`.

```bash
terraform init -backend-config="bucket=<state-bucket>" -backend-config="dynamodb_table=<lock-table>"
terraform workspace select dev || terraform workspace new dev
terraform plan -var="stage=dev"
terraform apply -var="stage=dev"

terraform output websocket_stage_url
terraform output -raw websocket_api_key
```

The API key is also stored as a SecureString at `/game-server/<stage>/websocket/api-key`, where the authorizer reads it.

## Test

```bash
pip install boto3
python3 -m unittest discover -s tests -p "test_*.py" -v
python3 scripts/test_voice_client.py --mode local
```

`test_voice_client.py --mode local` runs the authorizer → connect → ping → message → disconnect chain with mocked AWS clients. Its timings show handler logic only, **not** real network latency.

## CI/CD

`.github/workflows/pr-checks.yaml` runs on every PR: Lambda unit tests, `bash -n` on all shell scripts and `terraform fmt -check`.

The deployment jobs (Terraform plan/apply, mod build, deploy) are currently **disabled** (`if: false`). When enabled, they authenticate with the `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` secrets. Moving to GitHub OIDC is a pending improvement.

## Monitoring

CloudWatch dashboard `<prefix>-observability` and alarms for:

- EC2 CPU > 85% for 2 minutes
- Any message in the EventBridge DLQ
- More than 5 errors per minute in the `message` Lambda

## Known limitations

- **API Gateway WebSockets charges per message and per connection-minute.** Fine for a small group; a dedicated UDP voice server is cheaper at scale.
- **Broadcast is a sequential loop** over the cached connection list (from a paginated DynamoDB scan). Partitioning by room (GSI) and parallel sends are next steps.
- **The connection cache is per Lambda container**, so new players or position changes can take up to the cache TTL to reach listeners served by other containers.
- **Positions are reported by the client** and can be spoofed. A real deployment should take them from the game server.
- **One shared API key.** Validating a Cognito JWT per player (Cognito is already provisioned) is the better option.
- **Audio uses SSE-S3 (AES256),** not a customer-managed KMS key.

## License

MIT — see [LICENSE](LICENSE).
