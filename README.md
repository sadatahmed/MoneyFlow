# MoneyFlow for iPhone

MoneyFlow is a personal finance tracker for iPhone, built with SwiftUI. It keeps your accounts,
spending, budgets and savings goals on your phone, and can sync them with your other phones
(iPhone or Android) through your own Firebase account.

It is the iOS twin of the [MoneyFlow Android app](https://github.com/sadatahmed/MoneyFlow-Android):
both apps share the same design, the same features and the same cloud data format.

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/dashboard.png" width="230" alt="Dashboard with total balance, 30-day trend and insights"><br><sub>Dashboard</sub></td>
    <td align="center"><img src="docs/screenshots/charts.png" width="230" alt="Cash flow chart and spending heatmap"><br><sub>Cash flow and heatmap</sub></td>
    <td align="center"><img src="docs/screenshots/spending.png" width="230" alt="Where it went category treemap and weekly rhythm"><br><sub>Where it went</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/transactions.png" width="230" alt="Transactions list with month summary, search and filters"><br><sub>Transactions</sub></td>
    <td align="center"><img src="docs/screenshots/note-suggestions.png" width="230" alt="Usual note chips for the Transport category"><br><sub>Note suggestions</sub></td>
    <td align="center"><img src="docs/screenshots/note-typing.png" width="230" alt="Matching past note in a bar above the keyboard"><br><sub>Suggestions while typing</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/accounts.png" width="230" alt="Accounts with net worth and accounts grouped by type"><br><sub>Accounts</sub></td>
    <td align="center"><img src="docs/screenshots/budgets.png" width="230" alt="Budgets with left to spend and per-category progress"><br><sub>Budgets</sub></td>
    <td align="center"><img src="docs/screenshots/goals.png" width="230" alt="Savings goals with monthly and yearly plans"><br><sub>Goals</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/import.png" width="230" alt="CSV import preview"><br><sub>CSV import</sub></td>
    <td></td>
    <td></td>
  </tr>
</table>

### Dark mode

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/dark-dashboard.png" width="230" alt="Dashboard in dark mode"><br><sub>Dashboard</sub></td>
    <td align="center"><img src="docs/screenshots/dark-transactions.png" width="230" alt="Transactions in dark mode"><br><sub>Transactions</sub></td>
  </tr>
</table>

<sub>Screenshots use made-up demo data.</sub>

## Features

**Dashboard**
- Total balance with a 30-day trend and this month's income and spending
- Insights: daily average, savings rate, change from last month, biggest spend
- Cash flow chart by week, month or year
- Spending heatmap for the last 17 weeks
- "Where it went" category treemap and a weekly spending rhythm
- Recent activity

**Transactions**
- Income and expenses with category, account, date and note
- Note suggestions: your usual notes for each category as chips, plus matching past notes above
  the keyboard while you type
- Repeating transactions (daily, weekly, monthly, yearly) with an optional end date
- Month-by-month list with a summary, search, and income / expense / transfer filters

**Accounts**
- Checking, savings, credit, cash and investment accounts, with a default account
- Net worth with a breakdown by account
- Transfers between accounts
- Per-account history with search

**Budgets and goals**
- Weekly, monthly or yearly budgets per category, with pace and status
- Optional notifications at 80% of a budget and when it goes over
- Savings goals with a target date, monthly and yearly saving plan, and deposits that can come
  from an account (or not). Deleting a goal returns its money to the accounts it came from.

**Settings and data**
- Your name, currency (amounts always show the currency sign) and light / dark / system theme
- Custom categories with an icon picker
- Import transactions from a CSV file (bank exports, spreadsheets or a MoneyFlow export)
- Export everything to CSV
- Cloud sync with Google or email sign-in

## Tech stack

| Area | Technology |
| --- | --- |
| Language | Swift |
| UI | SwiftUI, Swift Charts |
| Architecture | MVVM: SwiftUI views, view models, repositories |
| Storage | Core Data |
| Cloud sync | Firebase Authentication, Cloud Firestore (Swift Package Manager) |
| Sign-in | Google Sign-In for iOS, email and password |

- Runs on iOS 17.2 or later
- Built with Xcode 26

## Project structure

```
MoneyFlow/
├── App/          App entry point, root view and tabs
├── Core/
│   ├── Persistence/   Core Data stack
│   ├── Repositories/  Data access used by the view models
│   ├── Services/      Budget alerts, CSV import and export
│   └── Sync/          Firebase sign-in and the sync engine
├── Features/     One folder per screen: Accounts, Budget, Categories, Dashboard,
│                 Goals, Importing, Onboarding, Recurring, Settings, Sync, Transactions
├── Models/       Plain models and helpers (account types, budgets, goals…)
├── Shared/       Reusable components, design tokens, icons and formatting
└── MoneyFlow.xcdatamodeld   Core Data model (versioned, migrates automatically)
```

## Getting started

1. Clone the repository:

   ```bash
   git clone https://github.com/sadatahmed/MoneyFlow.git
   ```

2. Open `MoneyFlow.xcodeproj` in Xcode. Swift packages (Firebase, Google Sign-In) download on
   first open.
3. Choose your own team under **Signing & Capabilities** if you run on a real iPhone.
4. Run the `MoneyFlow` scheme on a simulator or iPhone with iOS 17.2 or later.

The app works fully offline without any setup. Cloud sync needs the Firebase steps below; until
then Settings shows cloud sync as "Not available".

## Cloud sync setup

Cloud sync uses your own Firebase project, and the same project can serve the Android app.

1. In the [Firebase console](https://console.firebase.google.com), add an **iOS app** with your
   bundle ID (the project uses `sadat.MoneyFlow`).
2. Download `GoogleService-Info.plist` and add it to the `MoneyFlow/` folder in Xcode.
3. In `MoneyFlow/Info.plist`, set the URL scheme under `CFBundleURLTypes` to the
   `REVERSED_CLIENT_ID` value from your `GoogleService-Info.plist`, so Google sign-in can return
   to the app.
4. Turn on **Google** and **Email/Password** sign-in under Authentication.
5. Create a Firestore database and publish the security rules from the Android repository's
   [`firestore.rules`](https://github.com/sadatahmed/MoneyFlow-Android/blob/main/firestore.rules),
   so each person can only read and write their own data.

`GoogleService-Info.plist` is git-ignored. Never commit it.

## Privacy

- All data lives on the phone in Core Data; the app never waits for the network.
- With cloud sync on, data is stored under your own account in your Firebase project
  (`users/{uid}/…`) and nobody else can read it.

## Related

- Android app: [sadatahmed/MoneyFlow-Android](https://github.com/sadatahmed/MoneyFlow-Android)
