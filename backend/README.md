<p align="center">
  <a href="http://nestjs.com/" target="blank"><img src="https://nestjs.com/img/logo-small.svg" width="120" alt="Nest Logo" /></a>
</p>

[circleci-image]: https://img.shields.io/circleci/build/github/nestjs/nest/master?token=abc123def456
[circleci-url]: https://circleci.com/gh/nestjs/nest

  <p align="center">A progressive <a href="http://nodejs.org" target="_blank">Node.js</a> framework for building efficient and scalable server-side applications.</p>
    <p align="center">
<a href="https://www.npmjs.com/~nestjscore" target="_blank"><img src="https://img.shields.io/npm/v/@nestjs/core.svg" alt="NPM Version" /></a>
<a href="https://www.npmjs.com/~nestjscore" target="_blank"><img src="https://img.shields.io/npm/l/@nestjs/core.svg" alt="Package License" /></a>
<a href="https://www.npmjs.com/~nestjscore" target="_blank"><img src="https://img.shields.io/npm/dm/@nestjs/common.svg" alt="NPM Downloads" /></a>
<a href="https://circleci.com/gh/nestjs/nest" target="_blank"><img src="https://img.shields.io/circleci/build/github/nestjs/nest/master" alt="CircleCI" /></a>
<a href="https://discord.gg/G7Qnnhy" target="_blank"><img src="https://img.shields.io/badge/discord-online-brightgreen.svg" alt="Discord"/></a>
<a href="https://opencollective.com/nest#backer" target="_blank"><img src="https://opencollective.com/nest/backers/badge.svg" alt="Backers on Open Collective" /></a>
<a href="https://opencollective.com/nest#sponsor" target="_blank"><img src="https://opencollective.com/nest/sponsors/badge.svg" alt="Sponsors on Open Collective" /></a>
  <a href="https://paypal.me/kamilmysliwiec" target="_blank"><img src="https://img.shields.io/badge/Donate-PayPal-ff3f59.svg" alt="Donate us"/></a>
    <a href="https://opencollective.com/nest#sponsor"  target="_blank"><img src="https://img.shields.io/badge/Support%20us-Open%20Collective-41B883.svg" alt="Support us"></a>
  <a href="https://twitter.com/nestframework" target="_blank"><img src="https://img.shields.io/twitter/follow/nestframework.svg?style=social&label=Follow" alt="Follow us on Twitter"></a>
</p>
  <!--[![Backers on Open Collective](https://opencollective.com/nest/backers/badge.svg)](https://opencollective.com/nest#backer)
  [![Sponsors on Open Collective](https://opencollective.com/nest/sponsors/badge.svg)](https://opencollective.com/nest#sponsor)-->

## Description

[Nest](https://github.com/nestjs/nest) framework TypeScript starter repository.

## Project setup

```bash
$ pnpm install
```

## Database migrations

The `start`, `start:dev`, `start:debug`, and `start:prod` commands apply pending Prisma migrations before starting the backend. The Prisma CLI is installed as a production dependency so this also works in production.

The pending cleanup migration drops the former positions, stock/shipment, and warehouse tables and removes position permissions, permanently deleting their records.

To add tables or change the schema, create a migration first:

```bash
pnpm exec prisma migrate dev --name describe_change --config prisma7.config.ts
```

The next backend start applies that migration automatically. Starting the app does not infer migrations from uncommitted schema changes.

## Local development through the server SSH tunnel

Start `scripts/start-db-tunnel.ps1` from the repository root and keep its PowerShell window open. The tunnel forwards local `127.0.0.1:15432` to PostgreSQL on the server at `127.0.0.1:5432`. Configure the local `backend/.env` with the forwarded address; `.env.example` shows the expected URL shape. The backend container on the server should instead use the PostgreSQL Compose service name and port, for example `postgres:5432`.

The usual `start:dev` command runs `prisma migrate deploy` before starting. For a database shared with MVP, start the local backend with `pnpm run start:dev:tunnel`; it generates the Prisma client and starts watch mode without applying migrations. Do not run `start:dev`, `start`, `db:migrate`, or `migrate dev` against the shared MVP database unless you intentionally reviewed and approved the pending migrations. Prefer a separate development database.

## Authentication configuration

Set `JWT_SECRET` to a randomly generated secret before starting the backend. For production, also set `CORS_ORIGINS` to a comma-separated list of exact frontend origins. Without `CORS_ORIGINS`, only localhost origins are allowed.

Generate a JWT secret with:

```powershell
node -e "console.log(require('node:crypto').randomBytes(48).toString('base64url'))"
```

Authentication endpoints are `POST /auth/register`, `POST /auth/login`, `POST /auth/refresh`, `POST /auth/logout`, and `GET /auth/me`. Public registration accepts an individual or legal-entity profile and creates an inactive account without a role. An administrator must assign a role and activate the account through user management before it can sign in. User management is available at `GET /users`, `POST /users`, `PATCH /users/:id`, and `PATCH /users/:id/status`; it requires the `user:manage` permission.

## Suppliers and buyers

- `GET /suppliers` lists active suppliers; `POST /suppliers` creates one; `PATCH /suppliers/:id` updates it; `DELETE /suppliers/:id` removes it from the directory without erasing its record. Fields: `name`, `taxId`, `registrationCountry` (`RB` or `RU`), `address`, `contactPerson`, `email`, and `phone`. Reading requires `supplier:read`; changes require `supplier:write`.
- `GET /buyers` lists active buyers; `POST /buyers` creates one; `PATCH /buyers/:id` updates it; `DELETE /buyers/:id` removes it from the directory without erasing its record. It uses the same fields and requires `buyer:read` or `buyer:write`.
- Assigning `SUPPLIER` or `BUYER` to a user creates or updates the linked directory record in the same database transaction. Changing between these roles archives the former linked directory record while preserving its history. Run `pnpm run db:seed` after initial migrations to add standard roles and permissions. Migrations add `STOREKEEPER` (read and assigned-warehouse operations) and `DRIVER` (stock read-only) when upgrading an existing database.

## Stock accounting

- `GET /stock/categories` lists categories; `POST /stock/categories` creates one with multipart fields `name`, `description`, and image file field `image`. `PATCH /stock/categories/:id` updates its text and optionally replaces the image; `DELETE /stock/categories/:id` deletes an empty category.
- `GET /stock/categories/:id/items` lists products, total quantities, and warehouse balances. Products support `POST /stock/categories/:id/items`, `PATCH /stock/items/:id`, and `DELETE /stock/items/:id`; products with stock or receipt history cannot be deleted. Product parameters may include an optional unit of measurement.
- `POST /stock/receipts` receives an invoice header and an `items` array of 1–100 product lines; each line has its own `categoryId`. Supplier, warehouse, contract, delivery date, vehicle, driver, and TTN/CMR are shared by all lines. The request creates or updates each product in its selected category, increments its warehouse balance, and saves all lines in one transaction. The former single-item request shape remains supported.
- `GET /stock/suppliers` and `GET /stock/warehouse-options` supply receipt form options. Warehouse CRUD (`GET`/`POST /stock/warehouses`, `PATCH`/`DELETE /stock/warehouses/:id`) requires `warehouse:manage`, granted only to `ADMIN`, `ACCOUNTANT`, and `APPROVER`; warehouses with receipt history cannot be deleted.
- `GET /stock/storekeepers` lists active users with the `STOREKEEPER` role, including their phone numbers, for warehouse assignment.
- `POST /stock/shipments` creates a shipment in `WAITING_STOREKEEPER`; shipment managers can create planned shipments without prices. `PATCH /stock/shipments/:id/confirmation` accepts `SHIP` or `REQUEST_CORRECTION` and the checked actual quantity for every line. A successful match marks the shipment `SHIPPED`; discrepancies create an in-app correction request visible with planned and actual quantities. Updating a correction request replaces the plan and resets line checks and status to `WAITING_STOREKEEPER`.
- Shipment creation, editing, and deletion require `stock:operate` or `stock:shipment:manage`; shipment managers are granted to accountants, while storekeepers can confirm only shipments on their assigned warehouse and create only `CASH` shipments. Storekeepers can view prices only for cash shipments; cashless shipment prices and totals are redacted from their API responses. `PATCH /stock/shipments/:id/pricing` requires `stock:shipment:price`, granted to accountants. Stock reads require `stock:read`; category changes require `stock:write`; product-position CRUD requires `stock:write` or `stock:item:manage`; receipts and issues require `stock:operate`. Storekeepers can create positions only on their assigned warehouse and can edit or delete only positions associated exclusively with it; other warehouse balances remain read-only. Warehouse CRUD is separately controlled by `warehouse:manage`. Category image uploads accept PNG, JPG, or WEBP up to 5 MB. Files are stored under `uploads/stock-categories` (or `STOCK_UPLOAD_DIR/stock-categories`) and served from `/uploads/stock-categories/`. Production deployments must persist that directory using a volume.

## Compile and run the project

```bash
# development
$ pnpm run start

# watch mode
$ pnpm run start:dev

# production mode
$ pnpm run start:prod
```

## Run tests

```bash
# unit tests
$ pnpm run test

# e2e tests
$ pnpm run test:e2e

# test coverage
$ pnpm run test:cov
```

## Deployment

When you're ready to deploy your NestJS application to production, there are some key steps you can take to ensure it runs as efficiently as possible. Check out the [deployment documentation](https://docs.nestjs.com/deployment) for more information.

If you are looking for a cloud-based platform to deploy your NestJS application, check out [Mau](https://mau.nestjs.com), our official platform for deploying NestJS applications on AWS. Mau makes deployment straightforward and fast, requiring just a few simple steps:

```bash
$ pnpm install -g @nestjs/mau
$ mau deploy
```

With Mau, you can deploy your application in just a few clicks, allowing you to focus on building features rather than managing infrastructure.

## Observability

In production applications, observability is essential for understanding how your system behaves, detecting issues early, and maintaining reliable performance.

[NestJS Observe](https://observe.nestjs.com) automatically instruments your NestJS application, giving you deep visibility into your system with minimal setup:

- **Distributed tracing:** Follow requests across services and understand how they flow through your system.
- **Waterfall analysis:** Visualize request execution and identify slow operations, bottlenecks, and unexpected delays.
- **Performance analysis:** Analyze application performance in real time and quickly pinpoint areas that need optimization.
- **Metrics:** Track key application and infrastructure metrics to understand system health and performance trends.
- **Logging:** Centralize and correlate logs with traces and other telemetry to make debugging easier.
- **Error tracking:** Detect errors quickly and investigate their root causes with the surrounding context.
- **SLA monitoring:** Track service-level objectives and identify when your application is approaching or exceeding defined thresholds.
- **Alarms and alerts:** Set up alerts for critical errors, performance degradation, SLA violations, and other anomalies so your team can react quickly.

This project is already instrumented. To connect it, run this and approve the code it prints at [observe.nestjs.com/link](https://observe.nestjs.com/link) - signing up for free if you have no account:

```bash
$ npx @nestjs/observe link
```

It writes the app key and secret into `.env` and makes every `nest start` script (`start`, `start:dev`, `start:debug`) load it. In production, set `OBSERVE_APP_KEY` and `OBSERVE_APP_SECRET` in the environment instead.

Or do it by hand: create an application and an API key at [observe.nestjs.com](https://observe.nestjs.com), and set the pair as `OBSERVE_APP_KEY` and `OBSERVE_APP_SECRET` in the environment the app runs in.

The free plan needs no payment details and covers 300,000 events a month. You can also browse the [live demo](https://www.observe-demo.nestjs.com/dashboard) first - the whole dashboard over a busy service's data, with nothing to install.

## Resources

Check out a few resources that may come in handy when working with NestJS:

- Visit the [NestJS Documentation](https://docs.nestjs.com) to learn more about the framework.
- For questions and support, please visit our [Discord channel](https://discord.gg/G7Qnnhy).
- To dive deeper and get more hands-on experience, check out our official video [courses](https://courses.nestjs.com/).
- Deploy your application to AWS with the help of [NestJS Mau](https://mau.nestjs.com) in just a few clicks.
- Auto-instrument your application with [NestJS Observe](https://observe.nestjs.com). Distributed tracing, metrics, and logging made easy. Error tracking and performance monitoring for your NestJS applications.
- Visualize your application graph and interact with the NestJS application in real-time using [NestJS Devtools](https://devtools.nestjs.com).
- Need help with your project (part-time to full-time)? Check out our official [enterprise support](https://enterprise.nestjs.com).
- To stay in the loop and get updates, follow us on [X](https://x.com/nestframework) and [LinkedIn](https://linkedin.com/company/nestjs).
- Looking for a job, or have a job to offer? Check out our official [Jobs board](https://jobs.nestjs.com).

## Support

Nest is an MIT-licensed open source project. It can grow thanks to the sponsors and support by the amazing backers. If you'd like to join them, please [read more here](https://docs.nestjs.com/support).

## Stay in touch

- Author - [Kamil Myśliwiec](https://twitter.com/kammysliwiec)
- Website - [https://nestjs.com](https://nestjs.com/)
- Twitter - [@nestframework](https://twitter.com/nestframework)

## License

Nest is [MIT licensed](https://github.com/nestjs/nest/blob/master/LICENSE).
