# Industrial Equipment Leasing Smart Contract

A comprehensive Clarity smart contract for managing industrial equipment leasing on the Stacks blockchain. This contract handles equipment registration, lease agreements, payments, deposits, and maintenance tracking with robust security features.

## Overview

This smart contract enables equipment owners to list their industrial equipment for lease and allows users to rent equipment through secure, blockchain-based agreements. All transactions are transparent, immutable, and automatically enforced.

## Core Features

### Equipment Management
- **Register Equipment**: List equipment with customizable daily rates and deposit requirements
- **Availability Control**: Toggle equipment availability status
- **Rate Updates**: Modify daily rental rates as needed
- **Condition Tracking**: Monitor equipment condition and maintenance history

### Lease Operations
- **Automated Agreements**: Create binding lease contracts with specified durations
- **Deposit Handling**: Automatic deposit collection and secure refund mechanism
- **Duration Tracking**: Block-based lease periods (144 blocks ≈ 1 day)
- **Multi-party Access**: Both lessor and lessee can end leases

### Payment System
- **Flexible Payments**: Make rental payments at any time during active lease
- **Payment History**: Complete transaction log for each lease
- **Overdue Detection**: Automatic identification of late payments (2-day grace period)
- **Cost Calculation**: Real-time lease cost computation based on elapsed time

### Maintenance Tracking
- **Service Records**: Document all maintenance activities
- **Cost Tracking**: Record maintenance expenses
- **History Preservation**: Complete maintenance timeline per equipment

## Technical Specifications

### Block Time Calculations
- **1 Day**: 144 blocks (~10 minutes per block)
- **Grace Period**: 288 blocks (2 days)
- Payments and lease durations are calculated based on block heights

### Data Structures

**Equipment Properties:**
- Owner principal
- Name, category, condition
- Daily rental rate (in microSTX)
- Required deposit amount
- Availability status
- Last maintenance block

**Lease Properties:**
- Equipment ID reference
- Lessor and lessee principals
- Start/end blocks
- Payment tracking
- Active status
- Deposit amount

## Function Reference

### Public Functions

#### `register-equipment`
Register new equipment for leasing.
```clarity
(register-equipment 
  (name (string-ascii 50))
  (category (string-ascii 30))
  (daily-rate uint)
  (deposit-amount uint)
  (condition (string-ascii 20)))
```
Returns: `(ok equipment-id)`

#### `create-lease`
Initiate a new lease agreement.
```clarity
(create-lease 
  (equipment-id uint)
  (duration-blocks uint))
```
- Transfers deposit to equipment owner
- Marks equipment as unavailable
- Returns: `(ok lease-id)`

#### `make-payment`
Submit rental payment for active lease.
```clarity
(make-payment 
  (lease-id uint)
  (amount uint))
```
- Transfers STX to lessor
- Updates payment history
- Returns: `(ok true)`

#### `end-lease`
Terminate lease and process deposit refund.
```clarity
(end-lease (lease-id uint))
```
- Validates no overdue payments
- Returns deposit to lessee
- Marks equipment as available
- Returns: `(ok true)`

#### `record-maintenance`
Log maintenance activities (owner only).
```clarity
(record-maintenance 
  (equipment-id uint)
  (description (string-ascii 100))
  (cost uint))
```
Returns: `(ok record-id)`

#### `update-availability`
Change equipment availability status (owner only).
```clarity
(update-availability 
  (equipment-id uint)
  (available bool))
```

#### `update-daily-rate`
Modify equipment rental rate (owner only).
```clarity
(update-daily-rate 
  (equipment-id uint)
  (new-rate uint))
```

### Read-Only Functions

- `get-equipment`: Retrieve equipment details
- `get-lease`: Fetch lease information
- `get-payment`: View payment record
- `get-maintenance`: Access maintenance record
- `calculate-lease-cost`: Compute current amount due
- `is-lease-overdue`: Check payment status

## Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner-only operation |
| u101 | Resource not found |
| u102 | Unauthorized access |
| u103 | Resource already exists |
| u104 | Invalid parameters |
| u105 | Lease already active |
| u106 | Lease inactive |
| u107 | Payment failed |
| u108 | Payment overdue |
| u109 | Insufficient deposit |

## Usage Example

### 1. Register Equipment
```clarity
(contract-call? .equipment-lease register-equipment 
  "Excavator CAT 320" 
  "Heavy Machinery" 
  u100000000  ;; 100 STX per day
  u500000000  ;; 500 STX deposit
  "Excellent")
```

### 2. Create Lease (30 days)
```clarity
(contract-call? .equipment-lease create-lease 
  u1          ;; equipment-id
  u4320)      ;; 30 days in blocks
```

### 3. Make Payment
```clarity
(contract-call? .equipment-lease make-payment 
  u1          ;; lease-id
  u1000000000) ;; 1000 STX
```

### 4. End Lease
```clarity
(contract-call? .equipment-lease end-lease u1)
```

## Security Features

- **Authorization Checks**: All sensitive operations verify caller identity
- **Deposit Protection**: Secured through contract escrow
- **Parameter Validation**: Input sanitization prevents invalid states
- **Overdue Protection**: Prevents deposit refund if payments overdue
- **State Management**: Prevents double-spending and conflicts

## Best Practices

1. **Equipment Owners**: Set realistic daily rates and adequate deposits
2. **Lessees**: Make timely payments to avoid overdue status
3. **Maintenance**: Record all service activities for equipment history
4. **Duration**: Plan lease durations carefully (cannot modify after creation)
5. **Monitoring**: Use read-only functions to track lease status

## Limitations

- Lease duration cannot be modified after creation
- Daily rates only apply to new leases (existing leases maintain original rate)
- Deposit refund requires no overdue payments
- Equipment must be available to create new lease

