# CLAUDE.md — square_sandbox_simulator

Ruby gem that simulates realistic Square POS sandbox data — entities, orders, payments, refunds — for testing and development. Feeds the planned Sandbox Manager dashboard alongside `clover_sandbox_simulator`.

## Quick Reference

```bash
bundle exec rubocop        # 0 offenses required
bundle exec rspec           # 0 failures, 100% line + 100% branch coverage
open coverage/index.html    # Inspect uncovered lines/branches
```

## Architecture Overview

```
lib/square_sandbox_simulator/
├── configuration.rb           # Settings, .env.json loader, timezone
├── database.rb                # Standalone ActiveRecord (no Rails)
├── seeder.rb                  # FactoryBot-based idempotent DB seeding
├── version.rb                 # v0.1.0
├── db/
│   ├── migrate/               # 8 migrations (UUID PKs, pgcrypto)
│   └── factories/             # 7 FactoryBot files (150+ traits)
├── data/                      # JSON seed data per business type
│   ├── restaurant/            # categories, items, discounts, tenders, tax_rates
│   ├── cafe_bakery/
│   ├── salon_spa/
│   └── ...7 more types
├── models/                    # ActiveRecord models
│   ├── record.rb              # Abstract base
│   ├── business_type.rb       # 9 types: restaurant, cafe_bakery, bar_nightclub, ...
│   ├── category.rb            # belongs_to business_type
│   ├── item.rb                # belongs_to category, price in cents
│   ├── simulated_order.rb     # Square order mirror with metadata JSONB
│   ├── simulated_payment.rb   # belongs_to simulated_order
│   ├── api_request.rb         # Full audit trail of every API call
│   └── daily_summary.rb       # Aggregated daily metrics
├── generators/
│   ├── entity_generator.rb    # Creates catalog + people in Square (idempotent)
│   ├── order_generator.rb     # Realistic orders: meal periods, tips, refunds
│   └── data_loader.rb         # DB-first, JSON fallback data access
└── services/
    ├── base_service.rb        # HTTP client, idempotency keys, audit logging
    └── square/
        ├── services_manager.rb    # Thread-safe lazy service registry
        ├── catalog_service.rb     # Categories, items, discounts, taxes
        ├── order_service.rb       # Create, search, update orders
        ├── payment_service.rb     # Payments, cash, refunds
        ├── customer_service.rb    # 20 default customers
        └── team_service.rb        # 5 default team members
```

## Key Design Decisions

### DB-First, JSON Fallback
`DataLoader` checks `Database.connected?` — if a PostgreSQL DB is available, it queries `business_types`/`categories`/`items` tables. Otherwise it reads static JSON from `lib/data/{business_type}/`. Generators and CLI work with or without a DB.

### Idempotent Everything
- **Square API:** Every POST auto-injects `idempotency_key` (SecureRandom.uuid) via `BaseService#inject_idempotency_key`.
- **Entity creation:** `EntityGenerator` matches existing catalog entries by name (downcased) before creating.
- **DB seeding:** `Seeder` uses `find_or_create_by!` on unique keys. Safe to re-run.
- **Team/customers:** `ensure_team_members(count:)` and `ensure_customers(count:)` only create what's missing.

### Non-Blocking Audit Logging
Every API request/response is persisted to `api_requests` table. If DB is unavailable, the API call still executes — audit logging is wrapped in `rescue StandardError` so it never breaks the simulation. This data feeds the planned Sandbox Manager dashboard.

### Realistic Order Simulation
Orders follow real restaurant patterns:
- **Meal periods:** breakfast (7-10, 15%), lunch (11-14, 30%), happy_hour (15-17, 10%), dinner (17-21, 35%), late_night (21-23, 10%)
- **Daily volume:** weekday 40-60, friday 70-100, saturday 80-120, sunday 50-80
- **Dining:** HERE/TO_GO/DELIVERY ratios vary by period
- **Tips:** 15-25% dine-in, 0-15% takeout, 10-20% delivery
- **Payments:** 75% card, 25% cash
- **Refunds:** 5% of orders (configurable)

## Configuration

Settings loaded from environment variables or `.env.json`:

| Setting | Env Var | Default | Required |
|---------|---------|---------|----------|
| `location_id` | `SQUARE_LOCATION_ID` | — | Yes |
| `access_token` | `SQUARE_ACCESS_TOKEN` | — | Yes |
| `environment` | `SQUARE_ENVIRONMENT` | `https://connect.squareupsandbox.com/` | No |
| `square_version` | `SQUARE_VERSION` | `2024-01-18` | No |
| `business_type` | `BUSINESS_TYPE` | `:restaurant` | No |
| `tax_rate` | `TAX_RATE` | `8.25` | No |
| `database_url` | `DATABASE_URL` | — | No |
| `log_level` | `LOG_LEVEL` | `INFO` | No |

### `.env.json` Format

```json
{
  "DATABASE_URL": "postgres://user:pass@localhost/square_sandbox",
  "locations": [
    { "SQUARE_LOCATION_ID": "L...", "SQUARE_ACCESS_TOKEN": "EAAA...", "SQUARE_LOCATION_NAME": "Main" }
  ]
}
```

## CLI Commands

```bash
bin/simulate setup                  # Create entities (categories, items, discounts, taxes, team, customers)
bin/simulate generate -n 50         # Generate 50 orders for today
bin/simulate day                    # Generate full realistic day (breakfast → late night)
bin/simulate day -x 1.5             # 1.5x volume multiplier
bin/simulate status                 # Show entity counts
bin/simulate orders -l 10           # List recent orders
bin/simulate summary -d 2026-03-13  # Daily summary (requires DB)
bin/simulate delete --confirm       # Delete all entities
bin/simulate locations              # List .env.json locations
bin/simulate version                # Show version

# Database management
bin/simulate db create              # Create PostgreSQL database
bin/simulate db migrate             # Run migrations
bin/simulate db seed --type restaurant  # Seed specific business type
bin/simulate db reset --confirm     # Drop → create → migrate → seed
```

**Global flags:** `-v` (verbose/debug), `-l LOCATION_ID`, `-i INDEX` (location index)

## Database Schema

All tables use UUID primary keys (`pgcrypto`).

| Table | Purpose | Key Columns |
|-------|---------|-------------|
| `business_types` | 9 types (restaurant, cafe_bakery, ...) | `key` (unique), `industry`, `order_profile` (jsonb) |
| `categories` | ~81 categories across all types | `business_type_id` (FK), `name`, `sort_order`, `tax_group` |
| `items` | 1000+ items with prices in cents | `category_id` (FK), `name`, `price`, `sku`, `variants` (jsonb) |
| `simulated_orders` | Mirror of Square orders | `square_order_id`, `square_location_id`, `status`, `meal_period`, `dining_option`, `metadata` (jsonb) |
| `simulated_payments` | Mirror of Square payments | `simulated_order_id` (FK), `square_payment_id`, `tender_name`, `amount`, `status` |
| `api_requests` | Full audit trail | `http_method`, `url`, `request_payload` (jsonb), `response_payload` (jsonb), `response_status`, `duration_ms`, `error_message` |
| `daily_summaries` | Aggregated daily metrics | `merchant_id`, `business_date`, `order_count`, `total_revenue`, `breakdown` (jsonb) |

## Services & Square API Endpoints

| Service | Method | Square Endpoint |
|---------|--------|-----------------|
| CatalogService | `upsert_category(name:)` | POST `/v2/catalog/object` |
| CatalogService | `upsert_item(name:, price_cents:, category_id:)` | POST `/v2/catalog/object` |
| CatalogService | `upsert_discount(name:, percentage: \| amount_cents:)` | POST `/v2/catalog/object` |
| CatalogService | `upsert_tax(name:, percentage:)` | POST `/v2/catalog/object` |
| CatalogService | `list_catalog(types:)` | GET `/v2/catalog/list` |
| CatalogService | `delete_object(id)` | DELETE `/v2/catalog/object/{id}` |
| OrderService | `create_order(line_items:, discounts:, taxes:, customer_id:)` | POST `/v2/orders` |
| OrderService | `get_order(id)` | POST `/v2/orders/batch-retrieve` |
| OrderService | `search_orders(filters:)` | POST `/v2/orders/search` |
| OrderService | `calculate_order(line_items:)` | POST `/v2/orders/calculate` |
| PaymentService | `create_payment(order_id:, amount:, source_id:, tip_amount:)` | POST `/v2/payments` |
| PaymentService | `create_cash_payment(order_id:, amount:)` | POST `/v2/payments` |
| PaymentService | `refund_payment(payment_id:, amount:, reason:)` | POST `/v2/refunds` |
| CustomerService | `ensure_customers(count:)` | GET `/v2/customers` + POST `/v2/customers` |
| TeamService | `ensure_team_members(count:)` | POST `/v2/team-members/search` + POST `/v2/team-members` |

## Testing

**575 tests, 0 failures, 99.82% line coverage, 100% branch coverage.**

### Test Stack
- **RSpec** — `expect` syntax, documentation format
- **WebMock** — `disable_net_connect!`, all HTTP stubbed via `stub_request`
- **VCR** — `VCR.turned_off { example.run }` for specs using direct WebMock stubs; cassettes in `spec/cassettes/` for integration tests
- **FactoryBot** — all test data via factories (never manual `Model.new`)
- **DatabaseCleaner** — transaction strategy, truncation before suite
- **SimpleCov** — enforces 95% line, 60% branch minimums (actual: 99.82% / 100%)

### Test Helpers (`spec/spec_helper.rb`)
- `stub_square_credentials` — sets `SQUARE_ACCESS_TOKEN` and `SQUARE_LOCATION_ID` env vars
- All specs run inside `VCR.turned_off` blocks when using direct WebMock stubs
- `let(:base_url) { "https://connect.squareupsandbox.com/v2" }` — common across service specs

### Coverage
Every `if`/`else`, `case`/`when`, `&.` safe navigation, `||` fallback, ternary, and `rescue` branch is tested. Use `open coverage/index.html` to verify after changes.

## Business Types & Seed Data

| Type | Industry | Categories | Example Items |
|------|----------|------------|---------------|
| `restaurant` | food | appetizers, entrees, desserts, beverages | Buffalo Wings, NY Strip Steak, Tiramisu |
| `cafe_bakery` | food | coffee, pastries, breakfast, sandwiches | Latte, Croissant, Avocado Toast |
| `bar_nightclub` | food | draft beer, cocktails, wine, bar food | IPA Pint, Old Fashioned, Loaded Nachos |
| `food_truck` | food | tacos, burritos, sides, drinks | Carne Asada Taco, Elote, Horchata |
| `fine_dining` | food | first course, main course, desserts, wine | Foie Gras, Wagyu Beef, Crème Brûlée |
| `pizzeria` | food | pizzas, calzones, salads, drinks | Margherita, Meat Lovers Calzone |
| `retail_clothing` | retail | tops, bottoms, accessories | Cotton T-Shirt, Slim Jeans |
| `retail_general` | retail | electronics, home & kitchen | USB-C Cable, Ceramic Mug |
| `salon_spa` | service | haircuts, color, massage, nails | Men's Cut, Full Highlights, Swedish Massage |

## Adding a New Business Type

1. Create JSON files in `lib/square_sandbox_simulator/data/{type_name}/`: `categories.json`, `items.json`, `discounts.json`, `tenders.json`, `tax_rates.json`
2. Add FactoryBot traits in `lib/square_sandbox_simulator/db/factories/`: `business_types.rb`, `categories.rb`, `items.rb`
3. Add entry to `Seeder::SEED_MAP`
4. Write specs for the new data
5. Run `bundle exec rspec` — must pass with 100% coverage
