# NBA Data Hub

**Live demo:** https://enescaglar.com/#/demo/nba — on my [portfolio](https://enescaglar.com).

**NBA Data Hub** is a comprehensive NBA team management system for teams, players, coaches, staff, stadiums, and games. It pairs a MySQL schema (with stored procedures and triggers) with a Flask + Bootstrap web app, plus an optional Firebase-backed support/admin chat page.

## Quick Start

For anyone who just wants the commands - see the [Detailed Setup Guide](#detailed-setup-guide) below for explanations, verification steps, and troubleshooting.

```bash
# 1. Clone and install
git clone https://github.com/enescaglarr/NBA-Data-Hub-Project.git
cd NBA-Data-Hub-Project
python3 -m venv venv
source venv/bin/activate   # Windows: venv\Scripts\activate
pip install -r requirements.txt

# 2. Create + seed the database (creates basketball_management itself)
mysql -u root -p < NBA-Data-Hub-SQL.sql

# 3. Configure environment
cp .env.example .env
# open .env and fill in DB_* (and FIREBASE_* + ADMIN_EMAIL if you want the chat page - see the Firebase guide below)

# 4. Run
python3 app.py
```

Open `http://127.0.0.1:8000`. A Firebase project is only needed for the Support/Admin chat page - team/player/coach/staff/stadium/game management works without it.

---

## Detailed Setup Guide

### 1. Install prerequisites

You need Python 3, MySQL Server, and Git.

| Tool | Check if installed | Install if missing |
|---|---|---|
| Python 3 | `python3 --version` | [python.org/downloads](https://www.python.org/downloads/) |
| MySQL Server | `mysql --version` | macOS: `brew install mysql && brew services start mysql` · Windows/Linux: [dev.mysql.com/downloads](https://dev.mysql.com/downloads/mysql/) |
| Git | `git --version` | [git-scm.com/downloads](https://git-scm.com/downloads) |

On macOS, if MySQL was installed via Homebrew but isn't running: `brew services start mysql`. On Windows, MySQL Installer sets it up as a Windows service that starts automatically.

### 2. Clone the repo and install Python dependencies

```bash
git clone https://github.com/enescaglarr/NBA-Data-Hub-Project.git
cd NBA-Data-Hub-Project
python3 -m venv venv
```

Activate the virtual environment (you'll need to repeat this `source`/`activate` line every time you open a new terminal to work on the project):

```bash
source venv/bin/activate        # macOS / Linux
venv\Scripts\activate           # Windows (cmd/PowerShell)
```

Then install dependencies:

```bash
pip install -r requirements.txt
```

This installs Flask, flask-cors, mysql-connector-python, and python-dotenv into the virtual environment only - your system Python is untouched.

### 3. Create and seed the database

```bash
mysql -u root -p < NBA-Data-Hub-SQL.sql
```

You'll be prompted for your MySQL root password. This one command:
- Creates the `basketball_management` database (`CREATE DATABASE IF NOT EXISTS`) - no manual `CREATE DATABASE` step needed.
- Creates all 7 tables, 19 stored procedures, and 5 triggers.
- Seeds sample data for all 30 NBA teams (players, coaches, staff, stadiums, and sample games), so the app isn't empty on first run.
- Is safe to re-run at any time (it `DROP ... IF EXISTS`s everything first) if you want to reset back to the seed data.

**Verify it worked:**

```bash
mysql -u root -p basketball_management -e "SELECT COUNT(*) FROM team;"
```

Should print `30`.

### 4. Configure environment variables

```bash
cp .env.example .env
```

Open `.env` in an editor and fill in:

| Variable | What it is | Required? |
|---|---|---|
| `DB_HOST` | Usually `localhost` | Yes |
| `DB_USER` | Your MySQL username, usually `root` | Yes |
| `DB_PASSWORD` | Your MySQL password | Yes |
| `DB_NAME` | Can stay `basketball_management` | Yes |
| `FIREBASE_*` (7 values) | From your Firebase project - see the guide below | Only for the Support/Admin chat page |
| `ADMIN_EMAIL` | The email that gets the Admin Panel view on the Support/Admin chat page - see Step 3 and Step 7 in the Firebase guide below | Only for the Support/Admin chat page |

`.env` is gitignored - your real credentials never get committed. `.env.example` (with placeholder values) is the template that ships in the repo.

### 5. Run the application

```bash
python3 app.py
```

You should see:

```
 * Serving Flask app 'app'
 * Running on http://127.0.0.1:8000
```

Open `http://127.0.0.1:8000` in your browser. To stop the server, press `Ctrl+C` in that terminal.

**Troubleshooting:**

| Symptom | Cause | Fix |
|---|---|---|
| `Address already in use` / `Port 8000 is in use` | Another process (maybe a previous run of `app.py`) is already bound to port 8000 | Find and stop it: `lsof -i :8000` to see the PID, then `kill <pid>` - or set a different `PORT` in `.env` |
| `mysql.connector.errors.OperationalError: MySQL Connection not available` | The single DB connection dropped (idle timeout, DB restarted) | Already handled - `get_cursor()` in `app.py` calls `db.ping(reconnect=True)` before every query, so this should self-heal. If you still see it, confirm MySQL itself is running |
| `KeyError` on `DB_HOST` / `DB_PASSWORD` etc. at startup | `.env` is missing or incomplete | Make sure you ran `cp .env.example .env` and filled in the `DB_*` values |
| Everything works except the Support/Admin page | Firebase isn't configured yet | See the Firebase guide below - it's optional and doesn't affect the rest of the app |

---

## Firebase Setup Guide (Support/Admin Chat Page)

This section is only needed if you want the Support/Admin chat page working. Everything else in the app (teams, players, coaches, staff, stadiums, games) works without Firebase.

### Step 1 - Create a Firebase project

1. Go to [console.firebase.google.com](https://console.firebase.google.com) and sign in with a Google account.
2. Click **Add project**, give it a name (e.g. `nba-data-hub`), and finish the wizard (you can disable Google Analytics for this project - it isn't used).

### Step 2 - Enable Authentication

1. In the left sidebar: **Build -> Authentication -> Get started**.
2. Open the **Sign-in method** tab.
3. Enable **Email/Password** - this is how the admin account (and any registered users) log in.
4. Enable **Anonymous** - the "Continue as Guest" flow uses real Firebase Anonymous Auth under the hood (not a fake local ID), so this must be on or guests can't send messages.

### Step 3 - Create your admin account

1. Still in **Authentication**, open the **Users** tab.
2. Click **Add user**.
3. Enter an email and password. This is the account you'll log into the site with to see the Admin Panel - it can be any email address, it doesn't need to receive real mail (Email/Password sign-in doesn't send a verification email by default).
4. Remember this email - you'll need it again in Step 6.

### Step 4 - Create the Realtime Database

1. **Build -> Realtime Database -> Create Database**.
2. Pick a region close to you.
3. Start in **locked mode** (the default) - you'll paste in real rules in the next step, so a temporarily-locked database is fine and safer than leaving it in test mode.

### Step 5 - Publish the security rules

1. Still in **Realtime Database**, open the **Rules** tab.
2. Replace the contents with what's in [`firebase-database.rules.json`](firebase-database.rules.json) in this repo.
3. **Before publishing**, edit the two `auth.token.email === '...'` lines in that pasted JSON to match the admin email you created in Step 3 (not the placeholder email already in the file).
4. Click **Publish**.

These rules mean: the admin account can read/write every conversation thread; every other signed-in user (including anonymous guests) can only read/write their own thread; nobody unauthenticated can read or write anything.

### Step 6 - Get your web app config

1. Go to **Project Overview** (the gear icon -> **Project settings**, or the home icon).
2. Under **Your apps**, click the **`</>`** (Web) icon to register a new web app. Give it any nickname.
3. Firebase shows you a `firebaseConfig` object like this:
   ```js
   const firebaseConfig = {
     apiKey: "AIza...",
     authDomain: "your-project.firebaseapp.com",
     databaseURL: "https://your-project-default-rtdb.firebaseio.com",
     projectId: "your-project",
     storageBucket: "your-project.appspot.com",
     messagingSenderId: "123456789012",
     appId: "1:123456789012:web:abcdef123456"
   }
   ```
4. Copy each value into the matching variable in your `.env` file:

   | `.env` variable | `firebaseConfig` field |
   |---|---|
   | `FIREBASE_API_KEY` | `apiKey` |
   | `FIREBASE_AUTH_DOMAIN` | `authDomain` |
   | `FIREBASE_DATABASE_URL` | `databaseURL` |
   | `FIREBASE_PROJECT_ID` | `projectId` |
   | `FIREBASE_STORAGE_BUCKET` | `storageBucket` |
   | `FIREBASE_MESSAGING_SENDER_ID` | `messagingSenderId` |
   | `FIREBASE_APP_ID` | `appId` |

   No quotes needed in `.env` (e.g. `FIREBASE_PROJECT_ID=your-project`, not `FIREBASE_PROJECT_ID="your-project"`).

   These values aren't secret the way a server-side API key is - Firebase's own docs note the web `apiKey` is safe to expose client-side, since real protection comes from the security rules in Step 5, not from hiding this config. Even so, this project keeps it out of source control via `.env` for good hygiene and so nobody's specific Firebase project leaks into the repo by default.

### Step 7 - Point the app at your admin email

The frontend needs to know which logged-in email counts as "admin" (vs. a regular user). Flask reads this from `.env` and injects it into the page - no HTML editing needed.

1. Open `.env` and set `ADMIN_EMAIL` to the admin email from Step 3.
2. Make sure it's the exact same email you used in the Realtime Database rules in Step 5.

### Step 8 - Restart and test

```bash
python3 app.py
```

Flask reads `.env` on startup and injects the Firebase config into the page automatically - no rebuild step. Reload `http://127.0.0.1:8000`:

- **As a guest**: click "Continue as Guest", send a message. An automatic acknowledgement should appear shortly after (this comes from the app's code, not a real person).
- **As admin**: log in with the email/password from Step 3. You should land on the Admin Panel and see the guest's message in the user dropdown.

**Troubleshooting:**

| Symptom | Cause | Fix |
|---|---|---|
| `Failed to load users. Please check your Firebase rules or permissions.` | Rules weren't published yet, or the admin email in the rules doesn't match the account you logged in with | Re-check Step 5 - the email in the rules JSON must match your admin account's email exactly |
| Login/guest button does nothing, browser console shows a Firebase error about the API key or project not found | A `FIREBASE_*` value in `.env` doesn't match your project (typo, or copied from the wrong project) | Re-copy the values from Step 6 |
| Guest mode fails immediately | Anonymous sign-in isn't enabled | Revisit Step 2 and enable the **Anonymous** provider |

---

## Description of Files and Folders
1. **static/**:
   - Contains static assets used in the web application, including `background-image.jpg` (Photo by [Markus Spiske](https://unsplash.com/@markusspiske) on [Unsplash](https://unsplash.com/photos/ball-under-basketball-ring-BfphcCvhl6E)).

2. **templates/**:
   - Contains the main HTML file (`index.html`) for the web interface.

3. **app.py**:
   - Python backend script for handling interactions between the web application and the database.

4. **NBA-Data-Hub-SQL.sql**:
   - SQL script that creates the database, schema, stored procedures, and triggers, and seeds it with sample data for all 30 NBA teams (players, coaches, staff, stadiums, and sample games).

5. **requirements.txt**:
   - Python dependencies (Flask, flask-cors, mysql-connector-python, python-dotenv).

6. **.env.example**:
   - Template for the environment variables the app needs (MySQL credentials, Firebase config, and admin email). Copy it to `.env` and fill in your own values - `.env` itself is gitignored and never committed.

7. **firebase-database.rules.json**:
   - Realtime Database security rules to paste into the Firebase Console (Realtime Database -> Rules). Restricts each user/guest to their own chat thread and the admin account to all of them.

8. **LICENSE**:
   - MIT License.

9. **README.md**:
   - Documentation for the project.

## Features
### Database Features
- **Triggers**:
  - Every insert into `team_player`, `team`, `coach`, `staff_member`, or `game` is logged to `log_table` with a human-readable message and timestamp.
- **Stored Procedures**:
  - `GetAllPlayers`: Displays all players with detailed information.
  - `AddStaffMember`: Simplifies adding new staff members with parameters like age, salary, and job title.
  - `GetAllTeams`: Retrieves team data with team and stadium information.
  - Additional procedures for managing staff, coaches, games, and stadiums.

### Web Application Features
- **Support Page**:
  - Allows users and guests to send messages with specific subjects.
  - Messages are stored in the database and displayed with timestamps.
  - Admins can view and respond to all messages.
- **Admin Panel**:
  - View all messages from users and guests in one place.
  - Send real-time replies to users.
- **Privacy**:
  - Users and guests see only their own messages.
  - Admins can access all messages and respond securely.

### Real-Time Integration
- Built with **Firebase Realtime Database** to provide real-time updates for messages and admin responses.

## Technical Details
### SQL Concepts
- **Triggers**:
  - `AfterPlayerInsert`: Logs player additions.
  - `AfterTeamInsert`: Logs team additions.
  - `AfterCoachInsert`: Logs coach additions.
  - `AfterStaffMemberInsert`: Logs staff member additions.
  - `AfterGameInsert`: Logs game additions.
- **Stored Procedures**:
  - Manage and retrieve data for teams, players, staff, and stadiums.
- **Real-Time Updates**:
  - Messages and responses sync instantly using Firebase.

### Web Technologies
- **Frontend**:
  - Bootstrap for responsive design.
  - Firebase SDK for database interactions.
- **Backend**:
  - Flask (Python) serving the API and templated HTML.
  - Firebase Realtime Database for dynamic message handling.

## Example Usage
### User Flow
1. **As a Guest**:
   - Send a support message.
   - View your messages with timestamps.
2. **As a User**:
   - Log in to access personalized features.
   - Send messages and view responses in real time.
3. **As an Admin**:
   - Log in to view and respond to all user messages.
   - Manage NBA data through the database interface.

### Database Management
1. View all teams using `GetAllTeams` stored procedure.
2. Add a new player and trigger the `AfterPlayerInsert` trigger to log the addition.
3. Retrieve stadium information using the `GetAllStadiums` procedure.

## Credits
- **Çağla Güzel**
- **Enes Çağlar**
