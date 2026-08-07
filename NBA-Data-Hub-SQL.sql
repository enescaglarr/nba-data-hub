
CREATE DATABASE IF NOT EXISTS basketball_management;
USE basketball_management;

-- Drop existing objects first so this script can be re-run safely
DROP TRIGGER IF EXISTS AfterPlayerInsert;
DROP TRIGGER IF EXISTS AfterTeamInsert;
DROP TRIGGER IF EXISTS AfterCoachInsert;
DROP TRIGGER IF EXISTS AfterStaffMemberInsert;
DROP TRIGGER IF EXISTS AfterGameInsert;

DROP PROCEDURE IF EXISTS AddPlayer;
DROP PROCEDURE IF EXISTS GetTeamDetailsByName;
DROP PROCEDURE IF EXISTS AddTeam;
DROP PROCEDURE IF EXISTS GetAllTeams;
DROP PROCEDURE IF EXISTS GetAllPlayers;
DROP PROCEDURE IF EXISTS GetPlayerDetails;
DROP PROCEDURE IF EXISTS DeletePlayer;
DROP PROCEDURE IF EXISTS GetAllCoaches;
DROP PROCEDURE IF EXISTS AddCoach;
DROP PROCEDURE IF EXISTS DeleteCoach;
DROP PROCEDURE IF EXISTS SearchCoachByName;
DROP PROCEDURE IF EXISTS GetAllStaffMembers;
DROP PROCEDURE IF EXISTS AddStaffMember;
DROP PROCEDURE IF EXISTS DeleteStaffMember;
DROP PROCEDURE IF EXISTS SearchStaffByName;
DROP PROCEDURE IF EXISTS GetAllStadiums;
DROP PROCEDURE IF EXISTS AddStadium;
DROP PROCEDURE IF EXISTS getAllGames;
DROP PROCEDURE IF EXISTS addGame;

DROP TABLE IF EXISTS team_player;
DROP TABLE IF EXISTS coach;
DROP TABLE IF EXISTS staff_member;
DROP TABLE IF EXISTS game;
DROP TABLE IF EXISTS log_table;
DROP TABLE IF EXISTS change_log;
DROP TABLE IF EXISTS team;
DROP TABLE IF EXISTS stadium;


-- Create the Stadium table first
CREATE TABLE stadium (
    stadium_id INTEGER NOT NULL,
    stadium_name VARCHAR(30),
    location VARCHAR(30),
    capacity INTEGER,
    PRIMARY KEY (stadium_id)
);

-- Create the Team table next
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

-- Now create the Team Player table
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

-- Create the Coach table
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

-- Create the Staff Member table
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

-- Create the Game table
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

-- Create the Log Table
CREATE TABLE log_table (
    id INT AUTO_INCREMENT PRIMARY KEY,
    log_message VARCHAR(255),
    log_date DATETIME
);



DELIMITER //
CREATE PROCEDURE AddPlayer(
    IN playerName VARCHAR(30),
    IN playerAge INT,
    IN playerEmployeeId INT,
    IN playerSalary INT,
    IN playerJerseyNumber INT,
    IN playerPosition VARCHAR(30),
    IN playerTeamId INT
)
BEGIN
    -- Check if the team exists
    IF EXISTS (SELECT 1 FROM team WHERE team_id = playerTeamId) THEN
        -- Insert the player
        INSERT INTO team_player (name, age, employee_id, salary, jersey_number, position, team_id)
        VALUES (playerName, playerAge, playerEmployeeId, playerSalary, playerJerseyNumber, playerPosition, playerTeamId);
    ELSE
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Team does not exist.';
    END IF;
END;
//
DELIMITER ;

DELIMITER //
CREATE TRIGGER AfterPlayerInsert
AFTER INSERT ON team_player
FOR EACH ROW
BEGIN
    -- Log a message into a log_table
    INSERT INTO log_table (log_message, log_date)
    VALUES (CONCAT('Player ', NEW.name, ' added to Team ID: ', NEW.team_id), NOW());
END;
//
DELIMITER ;




DELIMITER //

CREATE PROCEDURE GetTeamDetailsByName(IN teamName VARCHAR(255))
BEGIN
    DECLARE teamId INT;

    -- Fetch the team_id based on the team_name
    SELECT team_id INTO teamId
    FROM team
    WHERE team_name = teamName;

    -- Check if the team exists
    IF teamId IS NULL THEN
        SELECT 'Team not found' AS error_message;
    ELSE
        -- Team details
        SELECT team_name, revenue
        FROM team
        WHERE team_id = teamId;
        -- Players in the team
        SELECT name AS player_name, position, salary
        FROM team_player
        WHERE team_id = teamId;

        -- Coaches in the team
        SELECT name AS coach_name, coaching_role, salary
        FROM coach
        WHERE team_id = teamId;

        -- Staff members in the team
        SELECT name AS staff_name, job_title, salary
        FROM staff_member
        WHERE team_id = teamId;

        -- Stadium details
        SELECT stadium_name, location, capacity
        FROM stadium
        WHERE stadium_id = (SELECT stadium_id FROM team WHERE team_id = teamId);
    END IF;
END;
//

DELIMITER ;


DELIMITER //

CREATE PROCEDURE AddTeam(
    IN newTeamId INT,
    IN newTeamName VARCHAR(255),
    IN newRevenue BIGINT,
    IN newStadiumId INT
)
BEGIN
    -- Check if the stadium exists
    IF EXISTS (SELECT 1 FROM stadium WHERE stadium_id = newStadiumId) THEN
        -- Insert the new team
        INSERT INTO team (team_id, team_name, revenue, stadium_id)
        VALUES (newTeamId, newTeamName, newRevenue, newStadiumId);
    ELSE
        -- Stadium does not exist, raise an error
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Stadium ID does not exist.';
    END IF;
END;
//

DELIMITER ;

DELIMITER //
CREATE TRIGGER AfterTeamInsert
AFTER INSERT ON team
FOR EACH ROW
BEGIN
    -- Log a message into a log_table
    INSERT INTO log_table (log_message, log_date)
    VALUES (CONCAT('Team ', NEW.team_name, ' (ID: ', NEW.team_id, ') added with Stadium ID: ', NEW.stadium_id), NOW());
END;
//
DELIMITER ;




DELIMITER //

CREATE PROCEDURE GetAllTeams(IN pageNumber INT, IN pageSize INT)
BEGIN
    DECLARE pageOffset INT;
    IF pageNumber IS NULL OR pageNumber < 1 THEN SET pageNumber = 1; END IF;
    IF pageSize IS NULL OR pageSize < 1 OR pageSize > 100 THEN SET pageSize = 20; END IF;
    SET pageOffset = (pageNumber - 1) * pageSize;

    SELECT
        t.team_id,
        t.team_name,
        t.revenue,
        s.stadium_name,
        s.location
    FROM team t
    INNER JOIN stadium s ON t.stadium_id = s.stadium_id
    ORDER BY t.team_id
    LIMIT pageSize OFFSET pageOffset;

    SELECT COUNT(*) AS total_count FROM team;
END;
//

DELIMITER ;

DELIMITER //

CREATE PROCEDURE GetAllPlayers(IN pageNumber INT, IN pageSize INT)
BEGIN
    DECLARE pageOffset INT;
    IF pageNumber IS NULL OR pageNumber < 1 THEN SET pageNumber = 1; END IF;
    IF pageSize IS NULL OR pageSize < 1 OR pageSize > 100 THEN SET pageSize = 20; END IF;
    SET pageOffset = (pageNumber - 1) * pageSize;

    SELECT
        employee_id,
        name AS player_name,
        age,
        salary,
        jersey_number,
        position,
        team_id
    FROM team_player
    ORDER BY employee_id
    LIMIT pageSize OFFSET pageOffset;

    SELECT COUNT(*) AS total_count FROM team_player;
END //

DELIMITER ;




DELIMITER //
CREATE PROCEDURE GetPlayerDetails(IN playerName VARCHAR(30))
BEGIN
    SELECT tp.name AS player_name, tp.age, tp.salary, tp.jersey_number, tp.position, t.team_name
    FROM team_player tp
    JOIN team t ON tp.team_id = t.team_id
    WHERE tp.name = playerName;
END;
//
DELIMITER ;


DELIMITER //
CREATE PROCEDURE DeletePlayer(IN playerEmployeeId INT)
BEGIN
    DELETE FROM team_player
    WHERE employee_id = playerEmployeeId;
END;
//
DELIMITER ;


DELIMITER //
CREATE PROCEDURE GetAllCoaches(IN pageNumber INT, IN pageSize INT)
BEGIN
    DECLARE pageOffset INT;
    IF pageNumber IS NULL OR pageNumber < 1 THEN SET pageNumber = 1; END IF;
    IF pageSize IS NULL OR pageSize < 1 OR pageSize > 100 THEN SET pageSize = 20; END IF;
    SET pageOffset = (pageNumber - 1) * pageSize;

    SELECT
        employee_id,
        name AS coach_name,
        age,
        salary,
        coaching_role,
        experience_years,
        team_id
    FROM coach
    ORDER BY employee_id
    LIMIT pageSize OFFSET pageOffset;

    SELECT COUNT(*) AS total_count FROM coach;
END //
DELIMITER ;


DELIMITER //
CREATE PROCEDURE AddCoach(
    IN coachName VARCHAR(30),
    IN coachAge INT,
    IN coachEmployeeId INT,
    IN coachSalary INT,
    IN coachRole VARCHAR(30),
    IN coachExperienceYears INT,
    IN coachTeamId INT
)
BEGIN
    -- Check if the team exists
    IF EXISTS (SELECT 1 FROM team WHERE team_id = coachTeamId) THEN
        -- Insert the coach
        INSERT INTO coach (name, age, employee_id, salary, coaching_role, experience_years, team_id)
        VALUES (coachName, coachAge, coachEmployeeId, coachSalary, coachRole, coachExperienceYears, coachTeamId);
    ELSE
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Team does not exist.';
    END IF;
END //
DELIMITER ;

DELIMITER //
CREATE TRIGGER AfterCoachInsert
AFTER INSERT ON coach
FOR EACH ROW
BEGIN
    -- Log a message into a log_table
    INSERT INTO log_table (log_message, log_date)
    VALUES (CONCAT('Coach ', NEW.name, ' added to Team ID: ', NEW.team_id), NOW());
END;
//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE DeleteCoach(IN coachEmployeeId INT)
BEGIN
    DELETE FROM coach
    WHERE employee_id = coachEmployeeId;
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE SearchCoachByName(IN coachName VARCHAR(30))
BEGIN
    SELECT
        employee_id,
        name AS coach_name,
        age,
        salary,
        coaching_role,
        experience_years,
        team_id
    FROM coach
    WHERE name LIKE CONCAT('%', coachName, '%');
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE GetAllStaffMembers(IN pageNumber INT, IN pageSize INT)
BEGIN
    DECLARE pageOffset INT;
    IF pageNumber IS NULL OR pageNumber < 1 THEN SET pageNumber = 1; END IF;
    IF pageSize IS NULL OR pageSize < 1 OR pageSize > 100 THEN SET pageSize = 20; END IF;
    SET pageOffset = (pageNumber - 1) * pageSize;

    SELECT
        employee_id,
        name AS staff_name,
        age,
        salary,
        job_title,
        team_id
    FROM staff_member
    ORDER BY employee_id
    LIMIT pageSize OFFSET pageOffset;

    SELECT COUNT(*) AS total_count FROM staff_member;
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE AddStaffMember(
    IN staffName VARCHAR(30),
    IN staffAge INT,
    IN staffEmployeeId INT,
    IN staffSalary INT,
    IN staffJobTitle VARCHAR(30),
    IN staffTeamId INT
)
BEGIN
    -- Check if the team exists
    IF EXISTS (SELECT 1 FROM team WHERE team_id = staffTeamId) THEN
        -- Insert the staff member
        INSERT INTO staff_member (name, age, employee_id, salary, job_title, team_id)
        VALUES (staffName, staffAge, staffEmployeeId, staffSalary, staffJobTitle, staffTeamId);
    ELSE
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Team does not exist.';
    END IF;
END //
DELIMITER ;

DELIMITER //
CREATE TRIGGER AfterStaffMemberInsert
AFTER INSERT ON staff_member
FOR EACH ROW
BEGIN
    -- Log a message into a log_table
    INSERT INTO log_table (log_message, log_date)
    VALUES (CONCAT('Staff member ', NEW.name, ' added to Team ID: ', NEW.team_id), NOW());
END;
//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE DeleteStaffMember(IN staffEmployeeId INT)
BEGIN
    DELETE FROM staff_member
    WHERE employee_id = staffEmployeeId;
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE SearchStaffByName(IN staffName VARCHAR(30))
BEGIN
    SELECT
        employee_id,
        name AS staff_name,
        age,
        salary,
        job_title,
        team_id
    FROM staff_member
    WHERE name LIKE CONCAT('%', staffName, '%');
END //
DELIMITER ;



DELIMITER //

CREATE PROCEDURE GetAllStadiums(IN pageNumber INT, IN pageSize INT)
BEGIN
    DECLARE pageOffset INT;
    IF pageNumber IS NULL OR pageNumber < 1 THEN SET pageNumber = 1; END IF;
    IF pageSize IS NULL OR pageSize < 1 OR pageSize > 100 THEN SET pageSize = 20; END IF;
    SET pageOffset = (pageNumber - 1) * pageSize;

    SELECT * FROM stadium
    ORDER BY stadium_id
    LIMIT pageSize OFFSET pageOffset;

    SELECT COUNT(*) AS total_count FROM stadium;
END //

DELIMITER ;



DELIMITER //

CREATE PROCEDURE AddStadium(
    IN newStadiumId INT,
    IN newStadiumName VARCHAR(255),
    IN newLocation VARCHAR(255),
    IN newCapacity INT
)
BEGIN
    INSERT INTO stadium (stadium_id, stadium_name, location, capacity)
    VALUES (newStadiumId, newStadiumName, newLocation, newCapacity);
END //

DELIMITER ;



DELIMITER //

CREATE PROCEDURE getAllGames(IN pageNumber INT, IN pageSize INT)
BEGIN
    DECLARE pageOffset INT;
    IF pageNumber IS NULL OR pageNumber < 1 THEN SET pageNumber = 1; END IF;
    IF pageSize IS NULL OR pageSize < 1 OR pageSize > 100 THEN SET pageSize = 20; END IF;
    SET pageOffset = (pageNumber - 1) * pageSize;

    SELECT
        g.game_id,
        g.date,
        g.score,
        g.opponent,
        g.stadium_id,
        t.team_name AS home_team
    FROM
        game g
    LEFT JOIN
        (SELECT DISTINCT stadium_id, team_name FROM team) t
    ON
        g.stadium_id = t.stadium_id
    ORDER BY g.game_id
    LIMIT pageSize OFFSET pageOffset;

    SELECT COUNT(*) AS total_count FROM game;
END //

DELIMITER ;


DELIMITER //

CREATE PROCEDURE addGame(
    IN newGameId INT,
    IN newGameDate DATE,
    IN newGameScore VARCHAR(255),
    IN newGameOpponent VARCHAR(255),
    IN newGameStadiumId INT
)
BEGIN
    INSERT INTO game (game_id, date, score, opponent, stadium_id)
    VALUES (newGameId, newGameDate, newGameScore, newGameOpponent, newGameStadiumId);
END //

DELIMITER ;

DELIMITER //
CREATE TRIGGER AfterGameInsert
AFTER INSERT ON game
FOR EACH ROW
BEGIN
    -- Log a message into a log_table
    INSERT INTO log_table (log_message, log_date)
    VALUES (CONCAT('Game ID: ', NEW.game_id, ' vs ', NEW.opponent, ' added at Stadium ID: ', NEW.stadium_id), NOW());
END;
//
DELIMITER ;


-- =====================================================================
-- Sample seed data: all 30 current NBA franchises, their arenas, one
-- notable player/head coach/staff member per team, and a handful of
-- recent-season sample games.
--
-- Team names, arenas and player/coach-team assignments reflect the
-- author's knowledge as of early 2026 - rosters and coaching staff can
-- change (trades, firings) after that, so double check before treating
-- this as current. Revenue figures are rough illustrative valuations,
-- not audited financials. Game scores/dates are representative demo
-- data, not verified official box scores.
-- =====================================================================

INSERT INTO stadium (stadium_id, stadium_name, location, capacity) VALUES
(101, 'State Farm Arena', 'Atlanta, GA', 16600),
(102, 'TD Garden', 'Boston, MA', 19156),
(103, 'Barclays Center', 'Brooklyn, NY', 17732),
(104, 'Spectrum Center', 'Charlotte, NC', 19077),
(105, 'United Center', 'Chicago, IL', 20917),
(106, 'Rocket Mortgage FieldHouse', 'Cleveland, OH', 19432),
(107, 'American Airlines Center', 'Dallas, TX', 19200),
(108, 'Ball Arena', 'Denver, CO', 19520),
(109, 'Little Caesars Arena', 'Detroit, MI', 20332),
(110, 'Chase Center', 'San Francisco, CA', 18064),
(111, 'Toyota Center', 'Houston, TX', 18055),
(112, 'Gainbridge Fieldhouse', 'Indianapolis, IN', 17923),
(113, 'Intuit Dome', 'Inglewood, CA', 18000),
(114, 'Crypto.com Arena', 'Los Angeles, CA', 19079),
(115, 'FedExForum', 'Memphis, TN', 17794),
(116, 'Kaseya Center', 'Miami, FL', 19600),
(117, 'Fiserv Forum', 'Milwaukee, WI', 17341),
(118, 'Target Center', 'Minneapolis, MN', 19356),
(119, 'Smoothie King Center', 'New Orleans, LA', 16867),
(120, 'Madison Square Garden', 'New York, NY', 19812),
(121, 'Paycom Center', 'Oklahoma City, OK', 18203),
(122, 'Kia Center', 'Orlando, FL', 18846),
(123, 'Wells Fargo Center', 'Philadelphia, PA', 20478),
(124, 'PHX Arena', 'Phoenix, AZ', 17071),
(125, 'Moda Center', 'Portland, OR', 19393),
(126, 'Golden 1 Center', 'Sacramento, CA', 17608),
(127, 'Frost Bank Center', 'San Antonio, TX', 18418),
(128, 'Scotiabank Arena', 'Toronto, ON', 19800),
(129, 'Delta Center', 'Salt Lake City, UT', 18306),
(130, 'Capital One Arena', 'Washington, DC', 20356);

INSERT INTO team (team_id, team_name, revenue, stadium_id) VALUES
(1, 'Atlanta Hawks', 2600000000, 101),
(2, 'Boston Celtics', 6100000000, 102),
(3, 'Brooklyn Nets', 8000000000, 103),
(4, 'Charlotte Hornets', 3000000000, 104),
(5, 'Chicago Bulls', 4700000000, 105),
(6, 'Cleveland Cavaliers', 4500000000, 106),
(7, 'Dallas Mavericks', 4700000000, 107),
(8, 'Denver Nuggets', 4200000000, 108),
(9, 'Detroit Pistons', 3400000000, 109),
(10, 'Golden State Warriors', 8800000000, 110),
(11, 'Houston Rockets', 6700000000, 111),
(12, 'Indiana Pacers', 3400000000, 112),
(13, 'LA Clippers', 6500000000, 113),
(14, 'Los Angeles Lakers', 7900000000, 114),
(15, 'Memphis Grizzlies', 3400000000, 115),
(16, 'Miami Heat', 4300000000, 116),
(17, 'Milwaukee Bucks', 4300000000, 117),
(18, 'Minnesota Timberwolves', 4200000000, 118),
(19, 'New Orleans Pelicans', 3600000000, 119),
(20, 'New York Knicks', 7500000000, 120),
(21, 'Oklahoma City Thunder', 4700000000, 121),
(22, 'Orlando Magic', 3300000000, 122),
(23, 'Philadelphia 76ers', 5300000000, 123),
(24, 'Phoenix Suns', 4400000000, 124),
(25, 'Portland Trail Blazers', 3700000000, 125),
(26, 'Sacramento Kings', 4000000000, 126),
(27, 'San Antonio Spurs', 3900000000, 127),
(28, 'Toronto Raptors', 4200000000, 128),
(29, 'Utah Jazz', 4100000000, 129),
(30, 'Washington Wizards', 4700000000, 130);

INSERT INTO team_player (name, age, employee_id, salary, jersey_number, position, team_id) VALUES
('Trae Young', 26, 1001, 45000000, 11, 'PG', 1),
('Jayson Tatum', 27, 1002, 55000000, 0, 'SF', 2),
('Cam Thomas', 23, 1003, 8000000, 24, 'SG', 3),
('LaMelo Ball', 24, 1004, 35000000, 1, 'PG', 4),
('Josh Giddey', 23, 1005, 8000000, 3, 'PG', 5),
('Donovan Mitchell', 29, 1006, 35000000, 45, 'SG', 6),
('Kyrie Irving', 33, 1007, 42000000, 11, 'PG', 7),
('Nikola Jokic', 30, 1008, 55000000, 15, 'C', 8),
('Cade Cunningham', 23, 1009, 12000000, 2, 'PG', 9),
('Stephen Curry', 37, 1010, 55000000, 30, 'PG', 10),
('Alperen Sengun', 23, 1011, 8000000, 28, 'C', 11),
('Tyrese Haliburton', 25, 1012, 45000000, 0, 'PG', 12),
('Kawhi Leonard', 34, 1013, 50000000, 2, 'SF', 13),
('Luka Doncic', 26, 1014, 50000000, 77, 'PG', 14),
('Ja Morant', 26, 1015, 40000000, 12, 'PG', 15),
('Bam Adebayo', 28, 1016, 37000000, 13, 'C', 16),
('Giannis Antetokounmpo', 30, 1017, 50000000, 34, 'PF', 17),
('Anthony Edwards', 24, 1018, 42000000, 5, 'SG', 18),
('Zion Williamson', 25, 1019, 37000000, 1, 'PF', 19),
('Jalen Brunson', 29, 1020, 34000000, 11, 'PG', 20),
('Shai Gilgeous-Alexander', 27, 1021, 40000000, 2, 'PG', 21),
('Paolo Banchero', 23, 1022, 13000000, 5, 'PF', 22),
('Joel Embiid', 31, 1023, 51000000, 21, 'C', 23),
('Devin Booker', 29, 1024, 49000000, 1, 'SG', 24),
('Shaedon Sharpe', 22, 1025, 6000000, 17, 'SG', 25),
('Domantas Sabonis', 29, 1026, 42000000, 10, 'C', 26),
('Victor Wembanyama', 22, 1027, 13000000, 1, 'C', 27),
('Scottie Barnes', 24, 1028, 40000000, 4, 'PF', 28),
('Lauri Markkanen', 28, 1029, 37000000, 23, 'PF', 29),
('Alex Sarr', 20, 1030, 12000000, 20, 'C', 30);

INSERT INTO coach (name, age, employee_id, salary, coaching_role, experience_years, team_id) VALUES
('Quin Snyder', 58, 2001, 5000000, 'Head Coach', 9, 1),
('Joe Mazzulla', 37, 2002, 6000000, 'Head Coach', 3, 2),
('Jordi Fernandez', 40, 2003, 3000000, 'Head Coach', 1, 3),
('Charles Lee', 41, 2004, 3000000, 'Head Coach', 1, 4),
('Billy Donovan', 60, 2005, 5000000, 'Head Coach', 8, 5),
('Kenny Atkinson', 58, 2006, 6000000, 'Head Coach', 4, 6),
('Jason Kidd', 52, 2007, 7000000, 'Head Coach', 7, 7),
('David Adelman', 41, 2008, 3000000, 'Head Coach', 1, 8),
('J.B. Bickerstaff', 46, 2009, 5000000, 'Head Coach', 8, 9),
('Steve Kerr', 60, 2010, 9000000, 'Head Coach', 11, 10),
('Ime Udoka', 47, 2011, 6000000, 'Head Coach', 3, 11),
('Rick Carlisle', 66, 2012, 8000000, 'Head Coach', 20, 12),
('Tyronn Lue', 48, 2013, 8000000, 'Head Coach', 8, 13),
('JJ Redick', 40, 2014, 8000000, 'Head Coach', 1, 14),
('Tuomas Iisalo', 39, 2015, 3000000, 'Head Coach', 1, 15),
('Erik Spoelstra', 55, 2016, 12000000, 'Head Coach', 17, 16),
('Doc Rivers', 63, 2017, 10000000, 'Head Coach', 24, 17),
('Chris Finch', 55, 2018, 7000000, 'Head Coach', 5, 18),
('Willie Green', 44, 2019, 5000000, 'Head Coach', 4, 19),
('Mike Brown', 55, 2020, 6000000, 'Head Coach', 5, 20),
('Mark Daigneault', 40, 2021, 7000000, 'Head Coach', 5, 21),
('Jamahl Mosley', 46, 2022, 5000000, 'Head Coach', 4, 22),
('Nick Nurse', 57, 2023, 8000000, 'Head Coach', 9, 23),
('Jordan Ott', 39, 2024, 3000000, 'Head Coach', 1, 24),
('Chauncey Billups', 49, 2025, 6000000, 'Head Coach', 5, 25),
('Doug Christie', 51, 2026, 3000000, 'Head Coach', 1, 26),
('Mitch Johnson', 38, 2027, 3000000, 'Head Coach', 1, 27),
('Darko Rajakovic', 47, 2028, 4000000, 'Head Coach', 2, 28),
('Will Hardy', 37, 2029, 5000000, 'Head Coach', 3, 29),
('Brian Keefe', 50, 2030, 3000000, 'Head Coach', 2, 30);

-- Staff names below are illustrative placeholders, not real front-office employees.
INSERT INTO staff_member (name, age, employee_id, salary, job_title, team_id) VALUES
('Michael Turner', 41, 3001, 75000, 'Team Manager', 1),
('Sarah Mitchell', 35, 3002, 90000, 'Athletic Trainer', 2),
('David Chen', 48, 3003, 150000, 'General Manager', 3),
('Laura Fitzgerald', 33, 3004, 62000, 'Scout', 4),
('James Patterson', 44, 3005, 95000, 'Marketing Director', 5),
('Emily Ross', 30, 3006, 80000, 'Head of Analytics', 6),
('Robert Hayes', 39, 3007, 70000, 'Communications Director', 7),
('Sophia Nguyen', 37, 3008, 68000, 'Facilities Manager', 8),
('William Foster', 42, 3009, 72000, 'Player Development Coach', 9),
('Olivia Bennett', 31, 3010, 60000, 'Equipment Manager', 10),
('Daniel Cruz', 45, 3011, 78000, 'Team Manager', 11),
('Grace Kim', 34, 3012, 92000, 'Athletic Trainer', 12),
('Matthew Reed', 50, 3013, 155000, 'General Manager', 13),
('Chloe Simmons', 29, 3014, 61000, 'Scout', 14),
('Andrew Price', 40, 3015, 97000, 'Marketing Director', 15),
('Natalie Brooks', 32, 3016, 82000, 'Head of Analytics', 16),
('Christopher Lane', 38, 3017, 71000, 'Communications Director', 17),
('Isabella Ward', 36, 3018, 69000, 'Facilities Manager', 18),
('Joshua Coleman', 43, 3019, 73000, 'Player Development Coach', 19),
('Amelia Ortiz', 28, 3020, 59000, 'Equipment Manager', 20),
('Ryan Sullivan', 46, 3021, 79000, 'Team Manager', 21),
('Hannah Peterson', 33, 3022, 91000, 'Athletic Trainer', 22),
('Nathan Gray', 49, 3023, 152000, 'General Manager', 23),
('Victoria Stone', 30, 3024, 63000, 'Scout', 24),
('Brandon Wells', 41, 3025, 96000, 'Marketing Director', 25),
('Samantha Reyes', 35, 3026, 81000, 'Head of Analytics', 26),
('Tyler Morgan', 37, 3027, 70000, 'Communications Director', 27),
('Rachel Dunn', 34, 3028, 67000, 'Facilities Manager', 28),
('Justin Palmer', 44, 3029, 74000, 'Player Development Coach', 29),
('Megan Ellis', 27, 3030, 58000, 'Equipment Manager', 30);

-- Illustrative sample games for demo purposes - not verified official results.
INSERT INTO game (game_id, date, score, opponent, stadium_id) VALUES
(1, '2025-10-22', '118-112', 'Miami Heat', 101),
(2, '2025-10-23', '124-109', 'New York Knicks', 102),
(3, '2025-10-24', '101-108', 'Toronto Raptors', 103),
(4, '2025-10-25', '112-119', 'Orlando Magic', 104),
(5, '2025-10-27', '99-115', 'Cleveland Cavaliers', 105),
(6, '2025-10-29', '120-118', 'Houston Rockets', 107),
(7, '2025-11-01', '128-121', 'Minnesota Timberwolves', 108),
(8, '2025-11-03', '104-110', 'Milwaukee Bucks', 109),
(9, '2025-11-05', '116-102', 'Sacramento Kings', 110),
(10, '2025-11-07', '109-113', 'San Antonio Spurs', 111),
(11, '2025-11-09', '121-117', 'Detroit Pistons', 112),
(12, '2025-11-11', '115-108', 'Phoenix Suns', 113),
(13, '2025-11-13', '110-121', 'Denver Nuggets', 114),
(14, '2025-11-15', '119-112', 'New Orleans Pelicans', 115),
(15, '2025-11-17', '126-101', 'Philadelphia 76ers', 121);
