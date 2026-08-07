---
title: "Database Application for NBA Teams"
subtitle: "NBA Data Hub — Combined Project Report (Phases 1–3)"
author: "Çağla Güzel - 36019, Enes Çağlar - 31109"
---

# 1. Project Title and Description

We are designing a database application for NBA teams, which includes entities such as teams, employees, stadiums, and games.

Each employee is either a team player, coach, or staff member. Every employee has a unique ID, name, age, and salary. Depending on the type of employee, they have additional attributes: team players have a position and jersey number, coaches have a coaching role and years of experience, and staff members have a job title.

Every employee must work for a team, and an employee cannot work for more than one team. Teams can have many employees, and every team must have at least one employee.

Each team has a unique ID, team name, and revenue. Teams must own a stadium with a unique stadium ID, name, location, and capacity. Every stadium must be owned by a team, and a stadium cannot be owned by two different teams.

Games among teams have attributes such as game ID, date, opponent, and score. Many games can be played in the same stadium at different times, but a game is played in only one stadium.

# 2. ER Model

![NBA Data Hub ER Diagram](ERD.png)

# 3. Relational Schema (Final Implementation)

The schema below is the final, implemented version used by the live application (`NBA-Data-Hub-SQL.sql`), refined from the initial Phase 1 draft: `revenue` was widened to `BIGINT`, text fields moved from fixed-width `CHAR` to `VARCHAR`, the redundant two-way foreign key between `team` and `stadium` was collapsed into a single direction, and a uniqueness constraint on jersey numbers per team was added.

```sql
CREATE TABLE stadium (
    stadium_id INTEGER NOT NULL,
    stadium_name VARCHAR(30),
    location VARCHAR(30),
    capacity INTEGER,
    PRIMARY KEY (stadium_id)
);

CREATE TABLE team (
    team_id INTEGER NOT NULL,
    team_name VARCHAR(30),
    revenue BIGINT,
    stadium_id INTEGER NOT NULL,
    PRIMARY KEY (team_id),
    FOREIGN KEY (stadium_id) REFERENCES stadium(stadium_id)
    ON UPDATE CASCADE
    ON DELETE RESTRICT
);

CREATE TABLE team_player (
    name VARCHAR(30),
    age INTEGER,
    employee_id INTEGER NOT NULL,
    salary INTEGER,
    jersey_number INTEGER,
    position VARCHAR(30),
    team_id INTEGER NOT NULL,
    PRIMARY KEY (employee_id),
    UNIQUE KEY uq_team_jersey (team_id, jersey_number),
    FOREIGN KEY (team_id) REFERENCES team(team_id)
    ON UPDATE CASCADE
    ON DELETE CASCADE
);

CREATE TABLE coach (
    name VARCHAR(30),
    age INTEGER,
    employee_id INTEGER NOT NULL,
    salary INTEGER,
    coaching_role VARCHAR(30),
    experience_years INTEGER,
    team_id INTEGER NOT NULL,
    PRIMARY KEY (employee_id),
    FOREIGN KEY (team_id) REFERENCES team(team_id)
    ON UPDATE CASCADE
    ON DELETE CASCADE
);

CREATE TABLE staff_member (
    name VARCHAR(30),
    age INTEGER,
    employee_id INTEGER NOT NULL,
    salary INTEGER,
    job_title VARCHAR(30),
    team_id INTEGER NOT NULL,
    PRIMARY KEY (employee_id),
    FOREIGN KEY (team_id) REFERENCES team(team_id)
    ON UPDATE CASCADE
    ON DELETE CASCADE
);

CREATE TABLE game (
    game_id INTEGER NOT NULL,
    date DATE,
    score VARCHAR(7),
    opponent VARCHAR(50),
    stadium_id INTEGER NOT NULL,
    PRIMARY KEY (game_id),
    FOREIGN KEY (stadium_id) REFERENCES stadium(stadium_id)
    ON UPDATE CASCADE
    ON DELETE CASCADE
);

CREATE TABLE log_table (
    id INT AUTO_INCREMENT PRIMARY KEY,
    log_message VARCHAR(255),
    log_date DATETIME
);
```

The `Employee` supertype from the ER diagram (`employee_id`, `name`, `age`, `salary`) is implemented via table-per-subtype: `team_player`, `coach`, and `staff_member` each carry the shared attributes plus their own role-specific columns, rather than a separate `employee` table.

# 4. Trigger Implementation

The schema defines five `AFTER INSERT` triggers. Each one writes a human-readable message and a timestamp into `log_table`, so there is always an audit trail of what was added to the database and when.

- **AfterPlayerInsert** — fires after a row is inserted into `team_player`. Logs a message such as *"Player Luke Kornet added to Team ID: 1"*.
- **AfterTeamInsert** — fires after a row is inserted into `team`. Logs a message such as *"Team New York Knicks (ID: 99999) added with Stadium ID: 14445"*.
- **AfterCoachInsert** — fires after a row is inserted into `coach`. Logs a message such as *"Coach Steve Kerr added to Team ID: 2"*.
- **AfterStaffMemberInsert** — fires after a row is inserted into `staff_member`. Logs a message such as *"Staff member Alice Johnson added to Team ID: 1"*.
- **AfterGameInsert** — fires after a row is inserted into `game`. Logs a message such as *"Game ID: 1 vs Golden State Warriors added at Stadium ID: 101"*.

Originally only the player and team triggers existed; the coach, staff, and game triggers were added afterwards to close the gap so that every entity that can be added through the application (not just players and teams) is logged consistently.

# 5. Stored Procedure Implementation

The database defines 19 stored procedures covering create/read/delete and search operations across all entities:

- **Players**: `AddPlayer`, `GetAllPlayers`, `GetPlayerDetails`, `DeletePlayer`
- **Coaches**: `AddCoach`, `GetAllCoaches`, `SearchCoachByName`, `DeleteCoach`
- **Staff**: `AddStaffMember`, `GetAllStaffMembers`, `SearchStaffByName`, `DeleteStaffMember`
- **Teams**: `AddTeam`, `GetAllTeams`, `GetTeamDetailsByName`
- **Stadiums**: `AddStadium`, `GetAllStadiums`
- **Games**: `addGame`, `getAllGames`

`GetAllPlayers()` returns every player's name, age, salary, jersey number, position, and team in one call. `GetAllStaffMembers()` and `AddStaffMember()` together let staff records be viewed and extended without hand-writing SQL each time — adding a new staff member and re-running `GetAllStaffMembers()` immediately shows the updated table. `GetAllCoaches()` mirrors the same pattern for coaches. `GetAllTeams()` joins `team` and `stadium` to show each team's ID, name, stadium, and location in one result set. `GetAllStadiums()` lists every stadium, including any just added through `AddStadium()`. `GetTeamDetailsByName()` is the most comprehensive read: given a team name, it returns the team's own details plus every player, coach, staff member, and the stadium associated with it.

# 6. Web Access Module

The NBA Data Hub website exposes the procedures above through dedicated sections: Manage NBA Teams, Manage NBA Players, Manage Coaches, Manage Staff, and Manage Games & Stadiums.

- **Manage NBA Teams** — view all teams, add a new team, and view team details (players, coaches, staff, and stadium for that team).
- **Manage NBA Players** — view all players, add a new player, search for a player by name, and delete a player by employee ID.
- **Manage Coaches** / **Manage Staff** — the same four operations (view, add, search, delete), applied to the coach and staff tables respectively.
- **Manage Games & Stadiums** — add and view games and stadiums.

Every add operation gives immediate feedback (e.g. "Player added successfully!") and, thanks to the triggers described in Section 4, is recorded in `log_table` at the same time.

# 7. Support Page for Users and Guests

The website lets a visitor continue as a guest or log in as a registered user to reach a support form where they can:

- Enter their name and pick a subject from *Missing Information*, *Incorrect Information*, *Access Issues*, or *Feedback and Suggestions*.
- Submit a message that is stored and displayed in a chat box.
- See their own past messages with timestamps below the message box.

Both the guest flow and the logged-in user flow reach the same support form; the difference is only in how the sender's identity is tracked (a generated guest ID stored in `localStorage` vs. an authenticated user ID).

# 8. Admin Panel

A dedicated admin account (`admin@gmail.com`) sees a different view of the same page: instead of the support form, it lists every message sent by every user and guest in one place, and lets the admin reply to any of them — the reply becomes visible to that sender immediately.

# 9. User Privacy

Message visibility is scoped by role:

- Guests and regular users can only see the messages they themselves sent.
- The admin account can see and respond to every message from every sender.

# 10. Real-Time Updates and Firebase Integration

The support/admin messaging feature is built on the Firebase Realtime Database and Firebase Authentication, intended to push new messages and admin replies to the page instantly without a manual refresh.

**Issue found and fixed while consolidating this report:** `templates/index.html` calls `initializeApp(firebaseConfig)` but never defines a `firebaseConfig` object anywhere in the file. As shipped, this throws `ReferenceError: firebaseConfig is not defined` the moment the page loads, which stops that entire `<script type="module">` block from running — meaning login, guest mode, the support form, the message list, and the admin panel did not actually initialize, despite being fully implemented in markup and logic. The Flask + MySQL CRUD pages (teams/players/coaches/staff/stadiums/games) were unaffected, since they use separate non-module `<script>` tags and plain HTML forms posting to the Flask backend.

**Fix applied:** a placeholder `firebaseConfig` object was added directly above the `initializeApp` call in `templates/index.html`, matching the shape Firebase expects (`apiKey`, `authDomain`, `databaseURL`, `projectId`, `storageBucket`, `messagingSenderId`, `appId`). This unblocks the module from throwing on load. The placeholder values must still be replaced with a real Firebase project's config (Firebase Console → Project Settings → General → *Your apps*) before the chat, login, and admin features will actually connect to a live backend.

Firebase security rules restrict reads/writes to authenticated users (admin, guest, or registered user), and prevent guests and regular users from reaching the admin panel or another user's data.

# Conclusion

- The relational schema, triggers, and stored procedures implement the full ER model for teams, employees (players/coaches/staff), stadiums, and games, with 19 stored procedures and 5 logging triggers covering every entity that can be added through the app.
- The web application exposes create/read/search/delete operations for every entity through a Flask + MySQL backend.
- A support and admin-panel layer was designed on top of Firebase for real-time messaging between guests/users and admins, with role-based visibility.
- While consolidating Phases 1–3 into this report, a blocking bug (`firebaseConfig` never defined) was found and fixed, so the real-time messaging feature described above now actually initializes; the remaining step is supplying a real Firebase project's credentials in place of the placeholder values.
