# Bookworm – Online Bookstore

SwiftUI iOS app with a Node.js/Express REST API and a PostgreSQL database.
Built for the AI Specialist capstone (Front end and Mobile) using IBM Bob.

## Customer journeys covered

| Journey | Where |
|---|---|
| Login, user authentication | `AuthView`, `POST /auth/login`, `POST /auth/register` (bcrypt + JWT, token in Keychain) |
| Home: order history with **Buy it again**, recommendations | `HomeView`, `GET /books/recommendations` |
| Browse by category and brand, search | `CatalogueView`, `GET /books?category=&brand=&q=` |
| Product page, tentative delivery date, related products | `BookDetailView`, `GET /books/{id}` |
| Basket | `CartView` (persisted locally) |
| Delivery address | `CheckoutView`, `GET/POST /addresses` |
| Gift points and payment option | `CheckoutView`, `POST /orders` |
| Purchase confirmation | `ConfirmationView` |
| Cancel within 48 hours | `OrdersView`, `POST /orders/{id}/cancel` |

Payment is **simulated**. The API records the chosen method; no card data is collected or stored.
1 gift point = 1 cent. New users start with 500 points.

## Project layout

```
backend/   Express 5 API, SQL schema and seed data, unit tests
ios/       SwiftUI app (Bookworm.xcodeproj), unit tests
docs/      openapi.yaml
```

## Prerequisites (install these first)

| # | Tool | Version | Needed for | Install |
|---|---|---|---|---|
| 1 | macOS | 14 (Sonoma) or newer | Running Xcode 16 | — |
| 2 | Xcode | 16 or newer | Building and running the iOS app and its tests | App Store, then open it once and accept the license |
| 3 | Xcode Command Line Tools | matches Xcode | git, compilers | `xcode-select --install` |
| 4 | iOS Simulator runtime | iOS 17 or newer | Running the app | Xcode → Settings → Components |
| 5 | Homebrew | latest | Installing the tools below | <https://brew.sh> |
| 6 | Node.js | 22 LTS or newer | Backend API | `brew install node` |
| 7 | PostgreSQL | 16 or newer | Database | `brew install postgresql@16 && brew services start postgresql@16` |
| 8 | Git | 2.40+ | Version control | included with Command Line Tools |
| 9 | GitHub account | — | Repository and pull request | <https://github.com> |
| 10 | GitHub CLI (optional) | latest | Creating the repo from the terminal | `brew install gh && gh auth login` |
| 11 | IBM Bob | latest | The capstone's AI-assisted workflow | Per your Bob installation guidelines |

Optional: Podman or Docker, only if you prefer running PostgreSQL in a container
(`docker-compose.yml` is included). Skip it if you installed PostgreSQL with Homebrew.

Check your setup:

```bash
xcodebuild -version      # Xcode 16+
node -v                  # v22+
psql --version           # 16+
git --version
```

## Run the backend

```bash
# 1. Database. Option A: Homebrew PostgreSQL (choose your own password when prompted)
createuser --pwprompt bookworm
createdb --owner bookworm bookworm
#    Option B: container (set your own values first)
#    export DB_USER=bookworm DB_NAME=bookworm DB_PASSWORD='<choose-a-password>'
#    podman login registry.redhat.io && podman compose up -d

# 2. Configure the API
cd backend
cp .env.example .env
#   edit .env: set DATABASE_URL to match the credentials above
#   and JWT_SECRET to the output of: openssl rand -base64 48

# 3. Install, create tables + sample books, start
npm install
npm run db:migrate
npm start            # http://127.0.0.1:3000 (health check: /health)
npm test             # business-rule unit tests
```

## Run the iOS app

Start the backend first (above), then:

```bash
open ios/Bookworm.xcodeproj
```

1. In Xcode, select the **Bookworm** scheme and an iPhone simulator (iOS 17+).
2. Optional: under Signing & Capabilities, choose your Team and change the bundle ID from `com.example.bookworm`. A team is only required for a physical device.
3. Press Cmd+R to run and Cmd+U to run the tests. Register a new account on the first screen.

The simulator reaches the API at `127.0.0.1:3000`. To use a real device or a remote API,
change `API_BASE_URL` in `ios/App/Info.plist`. Use an `https://` URL for anything other than local development.

## API documentation

See [`docs/openapi.yaml`](docs/openapi.yaml) (OpenAPI 3.1). Paste it into <https://editor.swagger.io> to browse.

## Data model

`users`, `categories`, `brands`, `books`, `addresses`, `orders`, `order_items` — see
[`backend/db/schema.sql`](backend/db/schema.sql). Money is stored as integer cents.

## Security notes

- Passwords hashed with bcrypt (cost 12); JWTs expire after 12 hours; auth endpoints are rate limited.
- All SQL is parameterised; request bodies are validated with zod; generic error messages are returned to clients.
- The API binds to `127.0.0.1` by default and reads secrets only from environment variables.
- Plain HTTP is allowed for local networking only. Put the API behind TLS for any shared deployment.

## Git workflow for the capstone

```bash
git init -b main
git add . && git commit -m "Initial Bookworm project"
git push -u origin main                  # after creating the GitHub repo (see below)

git switch -c feature/bookstore-capstone
# ...make changes...
git add -A && git commit -m "Describe the change"
git push -u origin feature/bookstore-capstone
# open a Pull Request on GitHub and add your manager as a reviewer/collaborator
```

Create the repository at <https://github.com/new> named `bookworm-ios-bookstore`
(or with `gh repo create bookworm-ios-bookstore --private --source . --push`),
then give your manager access under Settings → Collaborators.
