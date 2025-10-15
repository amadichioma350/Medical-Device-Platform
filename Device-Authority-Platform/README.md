# Medical Device Compliance Tracker Smart Contract

## Overview

A blockchain-based system for managing medical device registration, lifecycle tracking, regulatory compliance certification, and audit trails throughout the entire device lifecycle from manufacturing to decommissioning.

## Features

- **Device Registration**: Register new medical devices with unique identifiers
- **Lifecycle Management**: Track devices through various lifecycle stages
- **Compliance Certification**: Issue and manage regulatory certifications
- **Authorization Management**: Control who can issue certifications
- **Audit Trail**: Maintain immutable history of all device transitions
- **Ownership Transfer**: Transfer device ownership between principals

## Lifecycle Stages

The contract supports five distinct lifecycle stages:

1. **Manufacturing** (stage-manufacturing: u1)
2. **Testing** (stage-testing: u2)
3. **Active Use** (stage-active-use: u3)
4. **Maintenance** (stage-maintenance: u4)
5. **Retired** (stage-retired: u5)

## Certification Types

The system supports five types of regulatory certifications:

1. **FDA Certification** (cert-fda: u1)
2. **CE Mark** (cert-ce-mark: u2)
3. **ISO Standard** (cert-iso-standard: u3)
4. **Safety Certification** (cert-safety: u4)
5. **Quality Certification** (cert-quality: u5)

## Error Codes

- **ERR-UNAUTHORIZED (u100)**: Caller lacks necessary permissions
- **ERR-DEVICE-NOT-FOUND (u101)**: Device ID does not exist
- **ERR-INVALID-TRANSITION (u102)**: Invalid lifecycle transition
- **ERR-INVALID-STAGE (u103)**: Invalid lifecycle stage specified
- **ERR-INVALID-CERT-TYPE (u104)**: Invalid certification type
- **ERR-CERT-EXISTS (u105)**: Certification already exists
- **ERR-CERT-NOT-FOUND (u106)**: Certification not found
- **ERR-INVALID-PRINCIPAL (u107)**: Invalid principal address
- **ERR-DUPLICATE-DEVICE (u108)**: Device already registered

## Public Functions

### Device Management

#### register-new-device
```clarity
(register-new-device (device-id uint) (initial-stage uint))
```
Registers a new medical device with an initial lifecycle stage. Device ID must be between 1 and 999999999.

**Parameters:**
- `device-id`: Unique identifier for the device
- `initial-stage`: Initial lifecycle stage (u1-u5)

**Returns:** `(response bool uint)`

#### transition-lifecycle-stage
```clarity
(transition-lifecycle-stage (device-id uint) (new-stage uint))
```
Updates the lifecycle stage of an existing device. Only device owner or admin can perform this action.

**Parameters:**
- `device-id`: Device identifier
- `new-stage`: New lifecycle stage (u1-u5)

**Returns:** `(response bool uint)`

#### transfer-device-ownership
```clarity
(transfer-device-ownership (device-id uint) (new-owner principal))
```
Transfers ownership of a device to a new principal.

**Parameters:**
- `device-id`: Device identifier
- `new-owner`: Principal address of new owner

**Returns:** `(response bool uint)`

### Certification Authority Management

#### approve-certifier
```clarity
(approve-certifier (certifier principal) (cert-scope uint))
```
Authorizes a principal to issue certifications of a specific type. Admin only.

**Parameters:**
- `certifier`: Principal to authorize
- `cert-scope`: Certification type they can issue (u1-u5)

**Returns:** `(response bool uint)`

#### revoke-certifier
```clarity
(revoke-certifier (certifier principal) (cert-scope uint))
```
Revokes certification authority from a principal. Admin only.

**Parameters:**
- `certifier`: Principal to revoke
- `cert-scope`: Certification type scope

**Returns:** `(response bool uint)`

### Certification Management

#### grant-certification
```clarity
(grant-certification (device-id uint) (cert-type uint))
```
Issues a compliance certification for a medical device. Only authorized certifiers can issue certifications.

**Parameters:**
- `device-id`: Device identifier
- `cert-type`: Type of certification (u1-u5)

**Returns:** `(response bool uint)`

#### revoke-certification
```clarity
(revoke-certification (device-id uint) (cert-type uint))
```
Revokes an existing compliance certification. Admin or original issuer only.

**Parameters:**
- `device-id`: Device identifier
- `cert-type`: Type of certification

**Returns:** `(response bool uint)`

## Read-Only Functions

### check-certification-validity
```clarity
(check-certification-validity (device-id uint) (cert-type uint))
```
Checks if a device has a valid certification of the specified type.

**Returns:** `(response bool uint)`

### retrieve-device-history
```clarity
(retrieve-device-history (device-id uint))
```
Retrieves the complete lifecycle history for a device (up to 10 entries).

**Returns:** `(response (list 10 {stage: uint, timestamp: uint}) uint)`

### get-device-stage
```clarity
(get-device-stage (device-id uint))
```
Returns the current lifecycle stage of a device.

**Returns:** `(response uint uint)`

### get-certification-info
```clarity
(get-certification-info (device-id uint) (cert-type uint))
```
Retrieves detailed information about a specific certification.

**Returns:** `(response (optional certification-record) uint)`

### get-device-info
```clarity
(get-device-info (device-id uint))
```
Returns ownership and timing information for a device.

**Returns:** `(response {owner: principal, registered-at: uint, updated-at: uint} uint)`

### get-system-info
```clarity
(get-system-info)
```
Provides system-wide statistics and metadata.

**Returns:** `(response {total-registered-devices: uint, current-timestamp: uint, system-admin: principal} uint)`

### get-certifier-status
```clarity
(get-certifier-status (certifier principal) (cert-scope uint))
```
Checks the authorization status of a certifying authority.

**Returns:** `(response (optional certifier-record) uint)`

## Access Control

### Admin Privileges
- Register devices with any initial stage
- Approve and revoke certifiers
- Revoke any certification
- Transfer any device

### Device Owner Privileges
- Transition device lifecycle stages
- Transfer owned devices
- View device information

### Authorized Certifier Privileges
- Grant certifications within their scope
- Revoke their own issued certifications

## Data Structures

### Device Registry
Stores core device information including owner, current stage, lifecycle history, and timestamps.

### Certification Records
Maintains certification details including issuer, validity status, issuance date, and optional expiration.

### Authorized Certifiers
Registry of principals authorized to issue specific certification types.

### Transfer Log
Historical record of device ownership changes.

## Usage Example

```clarity
;; Admin approves a certifier for FDA certifications
(contract-call? .medical-device approve-certifier 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 cert-fda)

;; Manufacturer registers a new device
(contract-call? .medical-device register-new-device u12345 stage-manufacturing)

;; Transition device to testing stage
(contract-call? .medical-device transition-lifecycle-stage u12345 stage-testing)

;; Authorized certifier grants FDA certification
(contract-call? .medical-device grant-certification u12345 cert-fda)

;; Check certification validity
(contract-call? .medical-device check-certification-validity u12345 cert-fda)

;; Retrieve device history
(contract-call? .medical-device retrieve-device-history u12345)
```

## Security Considerations

- All state-changing operations include authorization checks
- Device IDs are validated to prevent invalid ranges
- Certification authority is strictly controlled
- Immutable audit trail prevents tampering
- Ownership verification required for device modifications

## Limitations

- Maximum 10 lifecycle history entries per device
- Device ID range: 1 to 999,999,999
- Certifications do not expire automatically (optional expiration field available)