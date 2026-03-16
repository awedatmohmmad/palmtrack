
## Goals
- Verify ethical sourcing with transparent attestations.
- Track batches from harvest through delivery.
- Keep the design simple, auditable, and production‑friendly.

## Roles
- Producer: registers and creates harvest batches.
- Certifier: registers and certifies batches with a score and notes hash.
- Buyer: registers and receives shipments.

## Core Objects
- Batch: immutable record of a harvest at a producer with weight, harvest date, and metadata hash.
- Verification: a certifier’s attestation for a batch, including score and notes hash.
- Shipment: movement of a batch from a sender to a receiver with timestamps and delivery confirmation.

## Compliance
A batch is considered ethically verified if it is certified and its latest verification score meets a configurable threshold encoded in the contract.

## Contract Features
- Self‑service registration for producers, certifiers, and buyers.
- Batch creation by producers.
- Certification by registered certifiers with an audit trail of verifications.
- Shipment creation by current holder and delivery confirmation by receiver.
- Read‑only getters for all key records.

## How to Use
1. Install Clarinet, then run:
   ```bash
   cd palmtrack
   clarinet check
   ```
2. Register an identity (producer/certifier/buyer) using the public registration functions.
3. Producers create batches; certifiers certify; shipments track custody and delivery.

## Public API (selected)
- `(register-producer (name (string-ascii 48)) (country (string-ascii 32))) -> (response bool uint)`
- `(register-certifier (name (string-ascii 48)) (org (string-ascii 48))) -> (response bool uint)`
- `(register-buyer (name (string-ascii 48)) (industry (string-ascii 32))) -> (response bool uint)`
- `(create-batch (weight-kg uint) (harvest-date uint) (meta-hash (buff 32))) -> (response uint uint)`
- `(certify-batch (batch-id uint) (score uint) (notes-hash (buff 32))) -> (response bool uint)`
- `(create-shipment (batch-id uint) (to principal)) -> (response uint uint)`
- `(mark-arrived (shipment-id uint)) -> (response bool uint)`
- `(verify-batch-ethics (batch-id uint)) -> (response bool uint)`

See the contract file `contracts/palm-ledger.clar` for the full interface.

## Development
- Lint/type checks are handled by Clarinet. Run `clarinet check` before committing.
- Tests are scaffolded in `tests/`; you can add additional scenarios with `vitest`.

## Notes
- No cross‑contract calls or traits are used.
- All variable‑length data is bounded by Clarity types (e.g., `string-ascii 48`, `buff 32`).
