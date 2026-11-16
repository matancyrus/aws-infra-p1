from fastapi import FastAPI
import pymysql
import boto3
import os
import json
app = FastAPI()

#Env
DB_HOST = os.environ.get("DB_HOST", "localhost")
DB_PORT = int(os.getenv("DB_PORT", "3306"))
DB_NAME = os.getenv("DB_NAME", "webapp")
DB_SECRET_ARN = os.environ.get("DB_SECRET_ARN")
AWS_REGION = os.getenv("AWS_REGION", "us-east-1")

#Functions
def get_db_credentials():
    client = boto3.client("secretsmanager", region_name=AWS_REGION)

    response = client.get_secret_value(
        SecretId=DB_SECRET_ARN
    )

    return json.loads(response["SecretString"])

#Endpoints
@app.get("/")
def root():
    return {"message": "FastAPI app is running"}

@app.get("/health") 
def health():
    return {"message": "/health works"}

@app.get("/db-test") 
def db_test():
    #get DB creds from AWS secret manager
    credentials = get_db_credentials()

    #initiate connection
    connection = pymysql.connect(
        host=DB_HOST,
        port=DB_PORT,
        database=DB_NAME,
        user=credentials["username"],
        password=credentials["password"]
    )
    with connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                CREATE TABLE IF NOT EXISTS db_test (
                    id INT PRIMARY KEY,
                    checks INT NOT NULL
                )
                """
            )
            cursor.execute(
                """
                INSERT INTO db_test (id, checks)
                VALUES (1, 1)
                ON DUPLICATE KEY UPDATE checks = checks + 1
                """
            )
            connection.commit()
        
            cursor.execute(
                "SELECT checks FROM db_test WHERE id = 1"
            )
            check_count = cursor.fetchone()[0]
    return {
        "message": "Database write and read succeeded",
        "check_count": check_count
    }