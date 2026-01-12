# 🎓 Scholarship Distribution App

A decentralized scholarship distribution platform built on Stacks blockchain using Clarity smart contracts. This application enables transparent, fair, and automated scholarship allocation based on recipient eligibility and merit.

## ✨ Features

- 🏛️ **Scholarship Creation**: Organizations can create scholarship funds with custom criteria
- 👥 **Recipient Registration**: Students can register with academic and financial information
- ✅ **Verification System**: Admin verification for recipient authenticity
- 📝 **Application Process**: Streamlined scholarship application workflow
- 🎯 **Merit-Based Allocation**: Automated eligibility scoring based on GPA and financial need
- 💰 **Secure Distribution**: Direct STX transfers to verified recipients
- 📊 **Transparency**: Public visibility of all allocations and distributions
- 🔐 **Access Control**: Role-based permissions for admins and scholarship creators
- 🎯 **Smart Matching**: AI-powered scholarship recommendation system with compatibility scoring
- 📈 **Milestone System**: Progressive distribution based on academic performance milestones
- 💸 **Fund Recovery**: Smart withdrawal mechanisms for unused and forfeited funds

## 🚀 Quick Start

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Stacks Wallet](https://www.hiro.so/wallet) for testing

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd Scholarship-Distribution-App
```

2. Run tests:
```bash
clarinet test
```

3. Deploy to local devnet:
```bash
clarinet integrate
```

## 📖 Usage Guide

### For Scholarship Creators 🏢

1. **Create a Scholarship**:
```clarity
(contract-call? .scholarship-distribution-app create-scholarship 
  "Merit Scholarship" 
  "For outstanding academic performance" 
  u1000000      ; 1000 STX
  u1000         ; deadline block
  u10           ; max 10 recipients
  u300          ; min GPA (3.0)
  u8            ; max financial need
  "engineering" ; field of study
  u5)           ; priority weight
```

2. **Create Performance Milestones**:
```clarity
(contract-call? .scholarship-distribution-app create-milestone 
  u1                    ; scholarship-id
  "Semester 1 Complete" ; title
  "Maintain 3.0+ GPA"   ; description
  u300                  ; required GPA
  u25                   ; 25% of funds
  u2000)                ; deadline block
```

3. **Review Applications**: Monitor applications and allocate funds to deserving candidates

4. **Distribute Funds**: Execute distribution to approved recipients

5. **Recover Unused Funds**:
```clarity
(contract-call? .scholarship-distribution-app withdraw-unallocated-funds u1)
```

### For Students 🎓

1. **Register as Recipient**:
```clarity
(contract-call? .scholarship-distribution-app register-recipient 
  "John Doe" 
  u350          ; GPA (3.50 * 100)
  u8            ; Financial need score (1-10)
  "engineering") ; Field of study
```

2. **Apply for Scholarships**:
```clarity
(contract-call? .scholarship-distribution-app apply-for-scholarship 
  u1  ; scholarship-id
  u1) ; recipient-id
```

3. **Get Smart Recommendations**:
```clarity
(contract-call? .scholarship-distribution-app get-scholarship-recommendations u1)
```

4. **Submit Milestone Claims**:
```clarity
(contract-call? .scholarship-distribution-app submit-milestone-claim 
  u1   ; scholarship-id
  u1   ; recipient-id
  u1   ; milestone-id
  u320) ; current GPA
```

5. **Forfeit if Needed**:
```clarity
(contract-call? .scholarship-distribution-app forfeit-allocation 
  u1 u1 "Unable to continue studies")
```

6. **Receive Funds**: Progressive STX distribution upon milestone completion

### For Admins 👮‍♀️

1. **Verify Recipients**:
```clarity
(contract-call? .scholarship-distribution-app verify-recipient u1)
```

2. **Verify Milestone Claims**:
```clarity
(contract-call? .scholarship-distribution-app verify-milestone-claim 
  u1 ; scholarship-id
  u1 ; recipient-id
  u1) ; milestone-id
```

3. **Allocate Scholarships**:
```clarity
(contract-call? .scholarship-distribution-app allocate-scholarship 
  u1      ; scholarship-id
  u1      ; recipient-id
  u100000) ; amount in microSTX
```

## 🔍 Key Functions

### Public Functions

| Function | Description | Access |
|----------|-------------|---------|
| `create-scholarship` | Create new scholarship fund | Anyone |
| `register-recipient` | Register as scholarship recipient | Anyone |
| `verify-recipient` | Verify recipient authenticity | Admin/Owner |
| `apply-for-scholarship` | Apply for available scholarship | Verified Recipients |
| `allocate-scholarship` | Allocate funds to recipient | Creator/Admin |
| `distribute-scholarship` | Transfer funds to recipient | Creator/Admin |
| `create-milestone` | Create performance milestones | Creator/Owner |
| `submit-milestone-claim` | Submit academic progress | Recipients |
| `verify-milestone-claim` | Verify milestone completion | Admin/Owner |
| `distribute-milestone-reward` | Transfer milestone rewards | Creator/Admin |
| `withdraw-unallocated-funds` | Withdraw unused funds after deadline | Creator |
| `forfeit-allocation` | Recipient forfeits scholarship | Recipients |
| `recover-expired-funds` | Recover funds from expired scholarship | Creator |
| `reclaim-forfeited-funds` | Reclaim funds from forfeitures | Creator |
| `emergency-withdraw` | Emergency fund recovery | Owner Only |
| `add-admin` | Grant admin permissions | Owner Only |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-scholarship` | Get scholarship details |
| `get-recipient` | Get recipient information |
| `get-allocation` | Get allocation details |
| `get-application` | Get application status |
| `get-scholarship-stats` | Get scholarship statistics |
| `get-recipient-eligibility` | Calculate eligibility score |
| `find-matching-scholarships` | Find compatible scholarships for recipient |
| `get-best-scholarship-match` | Get highest-scoring scholarship match |
| `check-scholarship-eligibility` | Check detailed eligibility criteria |
| `get-scholarship-recommendations` | Get filtered recommendations |
| `get-milestone` | Get milestone details |
| `get-milestone-claim` | Get claim status |
| `get-recipient-progress` | Get progress tracking |
| `get-milestone-status` | Get detailed milestone status |
| `get-available-milestones` | List scholarship milestones |
| `get-withdrawal-info` | Get withdrawal history |
| `get-forfeiture-info` | Get forfeiture details |
| `calculate-withdrawable-amount` | Calculate available funds |
| `get-scholarship-fund-status` | Get comprehensive fund status |

## 🏗️ Smart Contract Architecture

The contract uses several key data structures:

- **Scholarships**: Store scholarship metadata, funding, and limits
- **Recipients**: Track student profiles and verification status
- **Applications**: Manage scholarship applications and eligibility
- **Allocations**: Record approved funding allocations
- **Admin Permissions**: Control access to sensitive operations
- **Milestones**: Define performance-based funding stages
- **Claims**: Track milestone submissions and verifications
- **Progress**: Monitor recipient academic advancement
- **Withdrawals**: Track fund recovery and withdrawal history
- **Forfeitures**: Manage recipient-initiated scholarship forfeitures

## 📊 Eligibility & Matching System

### Base Eligibility Scoring
Recipients are scored based on:
- **GPA Weight**: 25x multiplier (max 400 GPA = 10,000 points)
- **Financial Need**: 10x multiplier (1-10 scale = 10-100 points)
- **Total Score**: GPA points + Financial need points

Example: 3.5 GPA + 8 financial need = (350 × 25) + (8 × 10) = 8,830 points

### Smart Matching Algorithm
The matching system calculates compatibility scores using:
- **GPA Match**: 100 points if meets minimum GPA requirement
- **Financial Need**: 100 points if within acceptable range
- **Field Match**: 200 points for exact field of study match
- **Priority Bonus**: Priority weight × 10 (up to 100 points)
- **Deadline Bonus**: 50 points if application deadline is valid
- **Threshold**: 150+ points required for recommendations

### Progressive Milestone System
Milestone-based distribution enables:
- **Performance Tracking**: Monitor GPA requirements and academic progress
- **Risk Reduction**: Distribute funds only after achievement verification
- **Incentive Structure**: Percentage-based rewards for milestone completion
- **Admin Verification**: Manual verification of academic achievements
- **Automated Distribution**: Direct STX transfer upon verified completion

### Smart Fund Recovery System
The recovery system protects scholarship providers:
- **Deadline-Based Withdrawal**: Recover unallocated funds after application deadline
- **Expiration Recovery**: Automatic recovery after 4320 blocks (~30 days) post-deadline
- **Recipient Forfeiture**: Students can forfeit scholarships they cannot complete
- **Forfeited Fund Reclaim**: Providers reclaim funds from forfeited allocations
- **Emergency Withdrawal**: Owner-controlled emergency fund recovery
- **Transparent Tracking**: Complete audit trail of all withdrawals and forfeitures

## 🛡️ Security Features

- ✅ Owner-based access control
- ✅ Role-based admin permissions
- ✅ Input validation and bounds checking
- ✅ Reentrancy protection through contract design
- ✅ Fund lockup until distribution
- ✅ Verification requirements for critical operations

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

Key test scenarios:
- Scholarship creation and funding
- Recipient registration and verification
- Application and allocation workflow
- Access control and permissions
- Edge cases and error handling

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## 📝 License

This project is licensed under the MIT License.

## 🆘 Support

For questions or support:
- Open an issue on GitHub
- Check the [Clarity documentation](https://docs.stacks.co/clarity/)
- Join the [Stacks Discord](https://discord.gg/stacks)

---

*Built with ❤️ on Stacks blockchain*
