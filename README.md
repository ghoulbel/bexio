# Bexio Timesheet Import Script (CSV → API)

Simple CLI script to import CSV time tracking into Bexio timesheets.

---

# API endpoints (required for setup)

Users (user_id):
[https://api.bexio.com/3.0/users](https://api.bexio.com/3.0/users)

Client services (client_service_id):
[https://api.bexio.com/2.0/client_service](https://api.bexio.com/2.0/client_service)

Projects (pr_project_id):
[https://api.bexio.com/2.0/pr_project](https://api.bexio.com/2.0/pr_project)

Project packages (pr_package_id):
[https://api.bexio.com/3.0/projects/](https://api.bexio.com/3.0/projects/)<pr_project_id>/packages

---

# CSV input

Semicolon-separated file.

Used fields:

* Datum → date
* Kurztext → description
* Stunden → duration (hours)
* Empfänger-PSP-Element → PSP code
* Bezeichnung → fallback name

---

# Mapping logic

Priority order:

1. PSP match (Empfänger-PSP-Element)
2. Fallback match (Bezeichnung contains keyword)

---

# Dry-run

Use `--dry-run` to simulate import.

It will:

* parse CSV
* resolve mapping
* build payload
* print output
* NOT call API

---

# Usage

Dry run:

./bexio.sh --token <API_TOKEN> --file data.csv --dry-run

Real import:

./bexio.sh --token <API_TOKEN> --file data.csv

---

# Authentication

Use environment variable:

export API_TOKEN="your_token"

or pass via CLI:

--token "your_token"

---

# Payload sent to API

Each CSV row becomes:

{
"user_id": 14,
"status_id": 3,
"client_service_id": 5,
"text": "Kurztext",
"allowable_bill": true,
"contact_id": 20,
"sub_contact_id": 37,
"pr_project_id": 7,
"pr_package_id": 122,
"tracking": {
"type": "duration",
"date": "YYYY-MM-DD",
"duration": "HH:MM"
}
}

---

