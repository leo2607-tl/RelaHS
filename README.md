# Homestay Management App

Homestay Management App is a Flutter-based operations platform built for multi-role homestay management, covering real-world workflows across property structure, contracts, operational tasks, monthly billing, bed change requests, notifications, payments, and internal communication.

> The entire user interface and system messaging are designed in Vietnamese to match the operational context of the product.

## Overview

The application is designed to digitize the day-to-day management of a homestay system through a role-based workflow model. It supports branch, room, and bed management while also connecting financial, operational, and resident-facing processes into one centralized application.

The product is structured around three main user roles:

- **Admin** for full operational control, approval flows, billing, contracts, and resource management.
- **Staff** for task execution, repair workflows, and completion reporting.
- **Resident** for contract visibility, billing follow-up, payment confirmation, bed change requests, and notifications.

## Objectives

- Digitize homestay operations from property management to billing workflows.
- Organize the accommodation hierarchy as **Branch → Room → Bed**.
- Track tools and equipment and handle maintenance through task-based repair workflows.
- Manage residency contracts and contract extension requests.
- Generate and finalize monthly bills for residents.
- Support payment confirmation, bed change requests, and role-based notifications.
- Improve collaboration between administrators, staff, and residents through a unified system.

## Tech Stack

- Flutter
- Firebase Authentication
- Cloud Firestore
- Firebase Storage

## Architecture

### Core Approach

- Multi-role application flow based on operational responsibilities.
- Real-time data handling for management and resident-facing modules.
- Service-based domain organization for business logic and data workflows.
- Vietnamese-first interface and system response design.

### Access Control

User roles are managed through flags stored in the `user` collection:

- `isAdmin`
- `isStaff`
- `isDisabled`
- `isVerify`

The home dashboard conditionally displays modules based on the active role.

## Project Structure

```text
lib/
├── main.dart
├── core/
├── models/
├── screens/
│   ├── auth/
│   ├── home/
│   ├── profile/
│   ├── chat/
│   └── management/
│       ├── branch_management/
│       ├── contract_management/
│       ├── monthly_billing/
│       ├── notifi_management/
│       ├── require_management/
│       ├── staff_management/
│       ├── staff_task_management/
│       ├── task_management/
│       ├── tool_management/
│       └── user_management/
└── services/
    ├── auth_services.dart
    ├── branch_services.dart
    ├── room_services.dart
    ├── bed_services.dart
    ├── tool_services.dart
    ├── user_services.dart
    ├── contract_services.dart
    ├── task_services.dart
    ├── monthly_billing_service.dart
    ├── payment_request_service.dart
    ├── require_services.dart
    └── chat_service.dart
```

## Core Modules

### 1. Branch Management

Responsible for managing branch-level information and the accommodation structure.

**Key capabilities**

- Create, edit, and delete branches.
- Manage branch information such as name, address, phone number, room types, and status.
- Assign the current administrator to a branch.
- Keep branch room counts synchronized.

**Main collection**

- `branches`

### 2. Room Management

Handles room-level administration within a branch.

**Key capabilities**

- Create, edit, and delete rooms under a branch.
- Manage floor, room type, and room gender type.
- Synchronize bed quantity and available bed count.

**Main collection**

- `rooms`

### 3. Bed Management

Manages bed allocation and rental state within rooms.

**Key capabilities**

- Create beds with a unique bed code and rental price.
- Track bed status such as available or occupied.
- Prevent duplicate bed codes within the same room.
- Synchronize room availability when bed status changes.

**Main collection**

- `beds`

### 4. Tool Management

Tracks tools and equipment across branch, room, and bed scopes.

**Key capabilities**

- Manage tools by physical scope.
- Report damaged tools.
- Confirm maintenance handling and save repair history.
- Search tools by name or description.

**Typical statuses**

- Active
- Damaged
- Waiting for repair
- Under repair

**Main collection**

- `tools`

### 5. Task Management

Supports operational task creation and assignment.

**Key capabilities**

- Create task types such as `free_task` and `fix_tool`.
- Assign tasks to staff members based on branch context.
- Prevent conflicts for tools already locked by another repair task.
- Track the full lifecycle of operational tasks.

**Task statuses**

- Created
- In progress
- Paused
- Completed
- Cancelled

**Main collections**

- `tasks`
- `task_completion_reports`

### 6. Staff Task Management

Focused on the staff execution workflow.

**Key capabilities**

- View assigned tasks.
- Accept tasks and move them into active work status.
- Submit completion reports with before-and-after images.
- Review personal task completion history.

### 7. User Management

Handles resident profiles and access conditions.

**Key capabilities**

- Manage resident profile information.
- Enable or disable accounts.
- Grant or revoke Admin and Staff roles.
- Track warnings.
- Search by branch, room, and bed.

**Main collection**

- `user`

### 8. Staff Management

Supports oversight of staff accounts and staff availability.

**Key capabilities**

- View all staff users.
- Track account status.
- Support staff coordination for operational needs.

### 9. Contract Management

Manages residency contracts and extension workflows.

**Key capabilities**

- Create, edit, and soft delete contracts.
- Support contract types such as `rental_contract` and `other_contract`.
- Store contract verification images.
- Handle resident extension requests and admin approval workflows.

**Contract statuses**

- `active`
- `expired`
- `terminated`
- `pending_extension`

**Extension request statuses**

- `pending`
- `confirmed`
- `approved`
- `rejected`

**Main collections**

- `contracts`
- `contract_extension_requests`

### 10. Monthly Billing

Handles billing generation and payment review workflows.

**Key capabilities**

- Create draft monthly bills based on `monthKey`.
- Combine shared and direct service charges.
- Add bed rental amount to calculate the final payable total.
- Finalize bills before payment confirmation begins.

**Bill statuses**

- `draft`
- `finalized`
- `cancelled`

**Main collection**

- `monthly_bills`

### 11. Bed Change Request Management

Supports resident requests for bed changes.

**Key capabilities**

- Submit bed change requests.
- Approve or reject requests.
- Update the resident's assigned bed when approved.
- Synchronize old and new bed statuses.
- Automatically create user notifications.

**Request statuses**

- `pending`
- `approved`
- `rejected`

**Main collections**

- `bed_change_requests`
- `notifications`

### 12. Notification Management

Displays user-facing system notifications.

**Examples of notification triggers**

- Bed change request submission, approval, or rejection.
- Operational and financial events related to the resident.

**Main collection**

- `notifications`

## Additional Features

### Payment Request Workflow

Residents can upload payment proof, create payment confirmation requests, and wait for admin approval or rejection.

**Request statuses**

- `pending`
- `approved`
- `rejected`

**Main collection**

- `payment_requests`

### Internal Chat

The application also supports internal communication workflows.

**Key capabilities**

- Direct chat between resident and branch admin.
- Group chat by branch.
- Support for text, image, and file sharing.
- Read-state tracking and unread count management.

**Main collections**

- `conversations`
- `messages`

## Typical Operational Flow

1. Admin creates the **Branch → Room → Bed** structure.
2. A resident is assigned to a specific branch, room, and bed.
3. Admin creates a residency contract.
4. Monthly bills are created as drafts and then finalized.
5. The resident submits payment confirmation.
6. Admin approves or rejects the payment request.
7. If equipment is damaged, a repair process is initiated through tool reporting, repair task assignment, and completion reporting.

## Getting Started

### Requirements

- Flutter SDK compatible with the project configuration.
- A configured Firebase project with the required platform setup files.

### Install dependencies

```bash
flutter pub get
```

### Run the application

```bash
flutter run
```

### Run by device

```bash
flutter run -d chrome
flutter run -d android
flutter run -d ios
```

### Analyze and test

```bash
flutter analyze
flutter test
```

### Build

```bash
flutter build apk
flutter build web
```

## Goal

Homestay Management App is designed to transform real operational workflows in the accommodation domain into a structured, role-based digital platform that supports administration, field execution, finance, and resident services in one unified application.
