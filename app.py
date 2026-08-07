import os
from flask import Flask, request, jsonify, render_template
import mysql.connector
from flask_cors import CORS
from dotenv import load_dotenv

load_dotenv()

app = Flask(__name__)
CORS(app)

# MySQL Connection - credentials come from .env (see .env.example)
db = mysql.connector.connect(
    host=os.environ["DB_HOST"],
    user=os.environ["DB_USER"],
    password=os.environ["DB_PASSWORD"],
    database=os.environ["DB_NAME"]
)


def get_cursor(dictionary=False):
    # A single long-lived connection drops on idle timeout / network blips;
    # ping(reconnect=True) transparently reconnects it before each request.
    db.ping(reconnect=True, attempts=3, delay=1)
    return db.cursor(dictionary=dictionary)

FIREBASE_CONFIG = {
    "apiKey": os.environ.get("FIREBASE_API_KEY", ""),
    "authDomain": os.environ.get("FIREBASE_AUTH_DOMAIN", ""),
    "databaseURL": os.environ.get("FIREBASE_DATABASE_URL", ""),
    "projectId": os.environ.get("FIREBASE_PROJECT_ID", ""),
    "storageBucket": os.environ.get("FIREBASE_STORAGE_BUCKET", ""),
    "messagingSenderId": os.environ.get("FIREBASE_MESSAGING_SENDER_ID", ""),
    "appId": os.environ.get("FIREBASE_APP_ID", ""),
}

ADMIN_EMAIL = os.environ.get("ADMIN_EMAIL", "")
FIREBASE_CONFIGURED = bool(FIREBASE_CONFIG["apiKey"] and FIREBASE_CONFIG["projectId"])



@app.route('/submit-form', methods=['POST'])
def submit_form():
    data = request.get_json()
    print(data)  # Debugging: View the received data
    # Perform any backend validation or additional logic
    return jsonify({"status": "success", "message": "Form submitted successfully!"})



@app.route('/')
def home():
    return render_template('index.html', firebase_config=FIREBASE_CONFIG, admin_email=ADMIN_EMAIL,
                            firebase_configured=FIREBASE_CONFIGURED)


@app.route('/add-player', methods=['POST'])
def add_player():
    data = request.json
    cursor = get_cursor(dictionary=True)  # Use dictionary cursor for better JSON response
    try:
        # Call the stored procedure
        cursor.callproc('AddPlayer', (
            data['name'],
            int(data['age']),
            int(data['employeeId']),
            int(data['salary']),
            int(data['jersey_number']),
            data['position'],
            int(data['team_id'])
        ))
        db.commit()

        # Fetch the latest log message (assuming the log_table is used)
        cursor.execute("SELECT log_message FROM log_table ORDER BY id DESC LIMIT 1")
        log_message = cursor.fetchone()

        return {
            "message": "Player added successfully!",
            "log": log_message['log_message'] if log_message else "No log available."
        }
    except mysql.connector.Error as e:
        db.rollback()
        return f"Error: {e.msg}", 400
    finally:
        cursor.close()



@app.route('/get-all-players', methods=['GET'])
def get_all_players():
    page = request.args.get('page', default=1, type=int)
    limit = request.args.get('limit', default=50, type=int)
    cursor = get_cursor(dictionary=True)
    try:
        # Call the stored procedure (paginated: page/limit query params, e.g. ?page=2&limit=20)
        cursor.callproc('GetAllPlayers', (page, limit))

        result_sets = list(cursor.stored_results())
        players = result_sets[0].fetchall()
        total_count = result_sets[1].fetchone()['total_count']

        response = jsonify(players)
        response.headers['X-Total-Count'] = str(total_count)
        return response
    except mysql.connector.Error as err:
        return f"Error: {err}", 400
    finally:
        cursor.close()


# Get Player Details
@app.route('/get-player-details/<string:player_name>', methods=['GET'])
def get_player_details(player_name):
    cursor = get_cursor(dictionary=True)
    try:
        cursor.callproc('GetPlayerDetails', [player_name])
        results = []
        for result in cursor.stored_results():
            results.extend(result.fetchall())
        if len(results) == 0:
            return jsonify({"error": "Player not found"}), 404
        return jsonify(results[0])  # Return the first (and only) player details
    except mysql.connector.Error as err:
        return f"Error: {err}", 400
    finally:
        cursor.close()

@app.route('/get-all-teams', methods=['GET'])
def get_all_teams():
    page = request.args.get('page', default=1, type=int)
    limit = request.args.get('limit', default=50, type=int)
    cursor = get_cursor(dictionary=True)
    try:
        # Call the stored procedure (paginated: ?page=&limit=)
        cursor.callproc('GetAllTeams', (page, limit))

        result_sets = list(cursor.stored_results())
        teams = result_sets[0].fetchall()
        total_count = result_sets[1].fetchone()['total_count']

        response = jsonify(teams)
        response.headers['X-Total-Count'] = str(total_count)
        return response
    except mysql.connector.Error as err:
        return f"Error: {err}", 400
    finally:
        cursor.close()

# Delete Player
@app.route('/delete-player/<int:employee_id>', methods=['DELETE'])
def delete_player(employee_id):
    cursor = get_cursor()
    try:
        cursor.callproc('DeletePlayer', [employee_id])
        db.commit()
        return "Player deleted successfully!"
    except mysql.connector.Error as e:
        db.rollback()
        return f"Error: {e}", 400
    finally:
        cursor.close()
        





@app.route('/get-team-details/<string:team_name>', methods=['GET'])
def get_team_details_by_name(team_name):
    cursor = get_cursor(dictionary=True)
    try:
        # Call the stored procedure
        cursor.callproc('GetTeamDetailsByName', [team_name])

        # Fetch the results of the procedure
        results = []
        for result in cursor.stored_results():
            results.append(result.fetchall())

        # If no team is found, the first result will contain the error message
        if 'error_message' in results[0][0]:
            return jsonify({"error": results[0][0]['error_message']}), 404

        # Extract details from results
        team_details = results[0][0]  # First result set: Team details
        players = results[1]          # Second result set: Players
        coaches = results[2]          # Third result set: Coaches
        staff = results[3]            # Fourth result set: Staff
           # Handle stadium details (single result)
        stadium = results[4][0] if len(results[4]) > 0 else None          # Fifth result set: Stadium

        return jsonify({
            "team": team_details,
            "players": players,
            "coaches": coaches,
            "staff": staff,
            "stadium": stadium
        })
    except mysql.connector.Error as err:
        return f"Error: {err}", 400
    finally:
        cursor.close()



@app.route('/add-team', methods=['POST'])
def add_team():
    data = request.json
    cursor = get_cursor(dictionary=True)
    try:
        cursor.callproc('AddTeam', (
            int(data['team_id']),
            data['team_name'],
            int(data['revenue']),
            int(data['stadium_id'])
        ))
        db.commit()

        # Fetch the latest log message
        cursor.execute("SELECT log_message FROM log_table ORDER BY id DESC LIMIT 1")
        log_message = cursor.fetchone()

        return {
            "message": "Team added successfully!",
            "log": log_message['log_message'] if log_message else "No log available."
        }
    except mysql.connector.Error as e:
        db.rollback()
        return f"Error: {e.msg}", 400
    finally:
        cursor.close()


@app.route('/get-all-coaches', methods=['GET'])
def get_all_coaches():
    page = request.args.get('page', default=1, type=int)
    limit = request.args.get('limit', default=50, type=int)
    cursor = get_cursor(dictionary=True)
    try:
        cursor.callproc('GetAllCoaches', (page, limit))
        result_sets = list(cursor.stored_results())
        coaches = result_sets[0].fetchall()
        total_count = result_sets[1].fetchone()['total_count']

        response = jsonify(coaches)
        response.headers['X-Total-Count'] = str(total_count)
        return response
    except Exception as e:
        return jsonify({'error': str(e)}), 500
    finally:
        cursor.close()



@app.route('/add-coach', methods=['POST'])
def add_coach():
    data = request.json
    cursor = get_cursor()
    try:
        cursor.callproc('AddCoach', [
            data['name'],
            data['age'],
            data['employee_id'],
            data['salary'],
            data['role'],
            data['experience_years'],
            data['team_id']
        ])
        db.commit()
        return "Coach added successfully!"
    except mysql.connector.Error as err:
        db.rollback()
        return f"Error: {err.msg}", 400
    finally:
        cursor.close()


@app.route('/delete-coach/<int:employee_id>', methods=['DELETE'])
def delete_coach(employee_id):
    cursor = get_cursor()
    try:
        cursor.callproc('DeleteCoach', [employee_id])
        db.commit()
        return "Coach deleted successfully!"
    except mysql.connector.Error as err:
        db.rollback()
        return f"Error: {err}", 400
    finally:
        cursor.close()


@app.route('/search-coach/<string:coach_name>', methods=['GET'])
def search_coach_by_name(coach_name):
    cursor = get_cursor(dictionary=True)
    try:
        cursor.callproc('SearchCoachByName', [coach_name])
        coaches = []
        for result in cursor.stored_results():
            coaches.extend(result.fetchall())
        return jsonify(coaches)
    except mysql.connector.Error as err:
        return f"Error: {err}", 400
    finally:
        cursor.close()


@app.route('/get-all-staff', methods=['GET'])
def get_all_staff():
    page = request.args.get('page', default=1, type=int)
    limit = request.args.get('limit', default=50, type=int)
    cursor = get_cursor(dictionary=True)
    try:
        # Call the correct stored procedure
        cursor.callproc('GetAllStaffMembers', (page, limit))

        result_sets = list(cursor.stored_results())
        staff = result_sets[0].fetchall()
        total_count = result_sets[1].fetchone()['total_count']

        response = jsonify(staff)
        response.headers['X-Total-Count'] = str(total_count)
        return response
    except Exception as e:
        print('Error fetching staff:', str(e))  # Debugging log
        return jsonify({'error': str(e)}), 500
    finally:
        cursor.close()



@app.route('/add-staff', methods=['POST'])
def add_staff():
    data = request.json
    cursor = get_cursor()
    try:
        cursor.callproc('AddStaffMember', [
            data['name'],
            data['age'],
            data['employee_id'],
            data['salary'],
            data['job_title'],
            data['team_id']
        ])
        db.commit()
        return "Staff member added successfully!"
    except mysql.connector.Error as err:
        db.rollback()
        return f"Error: {err.msg}", 400
    finally:
        cursor.close()


@app.route('/delete-staff/<int:employee_id>', methods=['DELETE'])
def delete_staff(employee_id):
    cursor = get_cursor()
    try:
        cursor.callproc('DeleteStaffMember', [employee_id])
        db.commit()
        return "Staff member deleted successfully!"
    except mysql.connector.Error as err:
        db.rollback()
        return f"Error: {err}", 400
    finally:
        cursor.close()


@app.route('/search-staff/<string:staff_name>', methods=['GET'])
def search_staff_by_name(staff_name):
    cursor = get_cursor(dictionary=True)
    try:
        cursor.callproc('SearchStaffByName', [staff_name])
        staff = []
        for result in cursor.stored_results():
            staff.extend(result.fetchall())
        return jsonify(staff)
    except mysql.connector.Error as err:
        return f"Error: {err}", 400
    finally:
        cursor.close()
        
@app.route('/get-all-stadiums', methods=['GET'])
def get_all_stadiums():
    page = request.args.get('page', default=1, type=int)
    limit = request.args.get('limit', default=50, type=int)
    cursor = get_cursor(dictionary=True)
    try:
        # Call the stored procedure (paginated: ?page=&limit=)
        cursor.callproc('GetAllStadiums', (page, limit))

        result_sets = list(cursor.stored_results())
        stadiums = result_sets[0].fetchall()
        total_count = result_sets[1].fetchone()['total_count']

        response = jsonify(stadiums)
        response.headers['X-Total-Count'] = str(total_count)
        return response, 200
    except mysql.connector.Error as err:
        return jsonify({"error": f"Error fetching stadiums: {err}"}), 400
    finally:
        cursor.close()


@app.route('/add-stadium', methods=['POST'])
def add_stadium():
    data = request.json
    print(data)  # Log the data
    cursor = get_cursor()
    try:
        cursor.callproc('AddStadium', [
            data['stadium_id'],
            data['stadium_name'],
            data['location'],
            data['capacity']
        ])
        db.commit()
        return "Stadium added successfully!", 200
    except mysql.connector.Error as err:
        db.rollback()
        return f"Error: {err.msg}", 400
    finally:
        cursor.close()



@app.route('/get-all-games', methods=['GET'])
def get_all_games():
    page = request.args.get('page', default=1, type=int)
    limit = request.args.get('limit', default=50, type=int)
    cursor = get_cursor(dictionary=True)
    try:
        # Call the stored procedure (paginated: ?page=&limit=)
        cursor.callproc('getAllGames', (page, limit))

        result_sets = list(cursor.stored_results())
        games = result_sets[0].fetchall()
        total_count = result_sets[1].fetchone()['total_count']

        response = jsonify(games)
        response.headers['X-Total-Count'] = str(total_count)
        return response, 200
    except mysql.connector.Error as err:
        return jsonify({"error": f"Error fetching games: {err}"}), 400
    finally:
        cursor.close()


        
@app.route('/add-game', methods=['POST'])
def add_game():
    data = request.json
    cursor = get_cursor()
    try:
        # Validate input
        if not all(key in data for key in ('game_id', 'date', 'score', 'opponent', 'stadium_id')):
            return jsonify({"error": "All fields (game_id, date, score, opponent, stadium_id) are required"}), 400

        # Call the stored procedure
        cursor.callproc('addGame', [
            data['game_id'],
            data['date'],
            data['score'],
            data['opponent'],
            data['stadium_id']
        ])
        db.commit()
        return jsonify({"message": "Game added successfully"}), 201
    except mysql.connector.Error as err:
        return jsonify({"error": f"Error adding game: {err}"}), 400
    finally:
        cursor.close()




if __name__ == '__main__':
    app.run(debug=True, port=int(os.environ.get("PORT", 8000)))
