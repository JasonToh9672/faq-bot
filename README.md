# FAQ Bot API

A FastAPI web API where users sign up, log in, and ask customer-support questions. Each user gets answers from a FAQ file, and their own chat history is saved in PostgreSQL.

[![Tests](https://github.com/JasonToh9672/faq-bot/actions/workflows/tests.yml/badge.svg)](https://github.com/JasonToh9672/faq-bot/actions/workflows/tests.yml)

**Live demo:** http://54.66.1.144:8000/docs

> The demo runs on plain HTTP (no HTTPS yet), so please sign up with a made-up username and password.

## What it does

- **Sign up and log in** with a username and password; login returns a JWT access token
- **Ask questions** (`/ask`) and get answers from `faq.txt` (refunds, passwords, delivery, support, accounts, payment)
- **Private history:** each user only sees their own questions and answers (`/history`)
- **Saved in PostgreSQL**, so the history survives restarts
- **Public FAQ list** (`/faq`) that works without logging in

## Screenshots

**All endpoints in Swagger UI** (the 🔒 ones need a login):

![Swagger UI with all endpoints](docs/images/01-docs.png)

**Logged in with the Authorize button:**

![Authorize dialog showing Authorized](docs/images/02-authorized.png)

**Asking a question:**

![POST /ask returning an answer](docs/images/03-ask.png)

**My own chat history:**

![GET /history returning only my messages](docs/images/04-history.png)

## Tech stack

- **API:** Python 3.13, FastAPI, Pydantic (input validation)
- **Database:** PostgreSQL 18 with psycopg 3
- **Auth:** PyJWT (access tokens), pwdlib with Argon2 (password hashing)
- **Tests:** pytest, GitHub Actions with a PostgreSQL service
- **Containers:** Docker, Docker Compose
- **Cloud:** AWS EC2, Systems Manager Parameter Store, IAM role, Elastic IP

## API endpoints

| Method | Endpoint | Login needed? | What it does |
|---|---|---|---|
| POST | `/signup` | No | Create an account (username 3–30 characters, password 8–100). `409` if the username is taken. |
| POST | `/login` | No | Check the password and return a JWT access token (valid for 30 minutes) |
| GET | `/me` | Yes | Show the logged-in user's id and username |
| POST | `/ask` | Yes | Ask a question, get an answer, and save both to my history |
| GET | `/faq` | No | List the topics the bot knows |
| GET | `/history` | Yes | Show only my own questions and answers |

Example: `POST /ask` with the body

```json
{ "question": "What is the delivery time" }
```

returns

```json
{
  "question": "What is the delivery time",
  "answer": "Delivery takes 3-5 working days within Malaysia."
}
```

## How it's deployed

```
Browser ──HTTP :8000──► AWS EC2 server (Ubuntu, t3.micro)
                          ├─ api container (FastAPI + uvicorn) ── port 8000 open to everyone
                          └─ db container (PostgreSQL 18) ─────── not exposed: only the api container can reach it
```

- **One EC2 server** runs both containers with **Docker Compose**.
- **Security group (firewall):** port 8000 is open to everyone, SSH (22) only from my IP, and the database port (5432) is closed.
- **No secret files on the server:** the database password and the JWT signing key are stored encrypted in **AWS Parameter Store**. The server reads them with its **IAM role** (least privilege: it can only read `/faq-bot/*`) through `compose.sh`, so there are no `.env` files and no access keys on the server.
- **Restarts by itself:** both containers use `restart: unless-stopped`, so the app comes back after a reboot, and the data lives in a Docker volume.
- **Fixed address:** an **Elastic IP**, so the link stays the same.
- **Deploying a change:** commit on my laptop → `git push` → `git pull` on the server → `./compose.sh up -d --build`.

## Run it locally

### Option A: with Docker (recommended)

1. Clone the repo:
   ```bash
   git clone https://github.com/JasonToh9672/faq-bot
   cd faq-bot
   ```
2. Copy the example settings file:
   ```bash
   copy .env.example .env     # Windows
   cp .env.example .env       # Mac or Linux
   ```
3. In `.env`, set `POSTGRES_PASSWORD` and `SECRET_KEY`. To make a random key:
   ```bash
   python -c "import secrets; print(secrets.token_hex(32))"
   ```
4. Start the API and the database:
   ```bash
   docker compose up -d --build
   ```
5. Open http://localhost:8000/docs

### Option B: without Docker

Needs Python 3.13 and PostgreSQL installed, with a database called `faqbot`.

1. Create and activate a virtual environment, then install the packages:
   ```bash
   python -m venv .venv
   .venv\Scripts\activate            # Windows
   source .venv/bin/activate         # Mac or Linux
   python -m pip install -r requirements.txt
   ```
2. Copy `.env.example` to `.env` and fill in `DATABASE_URL` and `SECRET_KEY`.
3. Create the tables, then start the server:
   ```bash
   python db.py
   python -m uvicorn api:app --reload
   ```
4. Open http://127.0.0.1:8000/docs

## Tests

The 14 tests in `test_api.py` cover signup, login, tokens, `/ask`, and private history. They use a **separate database** (`faqbot_test`) that is emptied before every test, so they never touch real data. The URL must contain "test", or the tests refuse to run.

1. Create a database called `faqbot_test` and set `TEST_DATABASE_URL` in `.env`.
2. Run:
   ```bash
   python -m pytest
   ```

**GitHub Actions** runs all the tests on every push, with its own PostgreSQL 18 service (see the badge at the top).

## Security notes

- Passwords are **hashed with Argon2**, never stored as plain text.
- Login gives the **same error** for an unknown username and a wrong password, so nobody can find out which usernames exist.
- Tokens **expire after 30 minutes**.
- Each user can **only read their own history**.
- **Secrets are never in Git:** `.env` is in `.gitignore` and `.dockerignore`, and the server reads its secrets from Parameter Store.

## Known limitations and next steps

- **No HTTPS or domain name yet:** the demo uses plain HTTP.
- **Simple keyword matching:** the bot matches text inside words, so it can give wrong answers (e.g. "ladybug" matches "bug").
- **One small server:** no load balancer and no automatic backups.
- **No rate limiting** on login or signup.

## What I learned

- How to design tables in PostgreSQL and query them safely from Python with `%s` parameters
- How login works: hashing passwords with Argon2, creating and checking JWTs, and protecting endpoints with FastAPI's `Depends`
- How to test an API against a separate test database with pytest fixtures, and run the tests automatically on every push with GitHub Actions
- How to package the app with Docker and run the API and database together with Docker Compose
- How to deploy on AWS EC2: security groups, SSH keys, and secrets from Parameter Store through an IAM role instead of access keys
- That with Pydantic validation, invalid input gets a `422` response and my function never runs

The original terminal version of the bot is still in `main.py`.