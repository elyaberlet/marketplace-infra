# Marketplace Infrastructure

This repository contains the master Docker Compose configuration for the Marketplace microservices application.

It provides centralized configuration, networking, and orchestration for all services and infrastructure components.

## Repository Structure

The following repositories must be cloned into the same parent directory:

```text
marketplace/
├── marketplace-infra/
│   ├── docker-compose.yml
│   ├── .env
│   ├── .env.example
│   └── README.md
├── api-gateway-module/
├── auth-module/
│   └── secrets/
│       ├── private_key.pem
│       └── public_key.pem
├── user-module/
├── order-module/
│   ├── Dockerfile
│   ├── pom.xml
│   └── src/
└── payment-module/
    ├── Dockerfile
    ├── pom.xml
    └── src/
```

## Architecture

The Marketplace application consists of the following services:

| Component | Description | Port |
|---|---|---:|
| API Gateway | Public entry point and request routing | 8080 |
| Auth Service | Authentication and JWT token management | 8082 |
| User Service | User management | 8081 |
| Order Service | Order management | Internal |
| Payment Service | Payment processing | Internal |
| Auth PostgreSQL | Auth Service database | Internal |
| User PostgreSQL | User Service database | Internal |
| Order PostgreSQL | Order Service database | 5434 |
| MongoDB | Payment Service database | Internal |
| Redis | API Gateway rate limiting | Internal |
| Kafka | Asynchronous event messaging | Internal |

The API Gateway is the public entry point. Internal service-to-service communication takes place through the Docker network.

## Configuration

### Environment Variables

1. Copy `.env.example` to `.env`.
2. Set the required database passwords and admin credentials.
3. Configure Order Service database credentials:
    - `ORDER_DB_USERNAME`
    - `ORDER_DB_PASSWORD`
4. Configure MongoDB credentials for Payment Service:
    - `MONGODB_DATABASE`
    - `MONGODB_USERNAME`
    - `MONGODB_PASSWORD`
5. Configure Kafka:
    - `KAFKA_BOOTSTRAP_SERVERS`
    - `PAYMENT_EVENTS_TOPIC`
6. Configure Payment Service:
    - `PAYMENT_GATEWAY_BASE_URL`
    - `SERVER_PORT`
7. Generate the RSA key pair as described in the Auth Service README and place the files in `auth-module/secrets/`.

The `.env` file contains sensitive configuration and must never be committed to the repository.

### RSA Keys

Auth Service requires an RSA key pair:

- `private_key.pem` — used to sign JWT tokens.
- `public_key.pem` — used by other services to verify JWT tokens.

Keep the private key secure and never commit it to the repository.

## Start the Application

Run the following commands from the `marketplace-infra` directory:

```bash
docker compose pull
docker compose up -d --build
```

Docker Compose starts the infrastructure components and Marketplace microservices.

Service images are pulled from GitHub Container Registry where configured. Services with local build definitions are built from their corresponding repositories.

## Check Running Containers

```bash
docker compose ps
```

## View Service Logs

To view logs of a specific service:

```bash
docker compose logs -f payment-service
```

Other examples:

```bash
docker compose logs -f auth-service
docker compose logs -f user-service
docker compose logs -f order-service
docker compose logs -f api-gateway
```

To view logs of all services:

```bash
docker compose logs -f
```

## Stop the Application

Stop containers and remove the Compose network while preserving database volumes:

```bash
docker compose down
```

To remove containers, networks, and named volumes:

```bash
docker compose down -v
```

**Warning:** The `-v` option permanently removes data stored in the Compose named volumes.

## Service Access

| Service | Access |
|---|---|
| API Gateway | `http://localhost:8080` |
| Auth Service | `http://localhost:8082` |
| User Service | `http://localhost:8081` |
| Order Service | Internal Docker network |
| Payment Service | Internal Docker network |
| Order PostgreSQL | `localhost:5434` |

The API Gateway is the public entry point to the Marketplace application. Internal services should be accessed through the gateway unless direct access is required for development or debugging.

## Docker Networking

Docker Compose uses dedicated networks to organize communication between services.

- `marketplace-network` — internal communication between application services and infrastructure.
- `public-network` — network used for externally accessible components.

Internal services communicate using Docker Compose service names rather than `localhost`.

## Data Persistence

Database data is stored in named Docker volumes.

The following components use persistent storage:

- Auth PostgreSQL
- User PostgreSQL
- Order PostgreSQL
- MongoDB

Restarting or recreating containers does not remove named volumes. Use `docker compose down -v` only when you intentionally want to delete persistent data.

## Related Repositories

- API Gateway Module
- Auth Module
- User Module
- Order Module
- Payment Module

## Kubernetes (Minikube)

### Requirements
Docker Desktop, Minikube, kubectl, Git Bash. The `.env` file and RSA keys must be prepared as described above.

### Deploy
Run from the `marketplace-infra` directory:

```bash
minikube start --cpus=4 --memory=8192
minikube addons enable ingress

minikube image build -t marketplace-api-gateway:k8s ../api-gateway-module
minikube image build -t marketplace-auth-service:k8s ../auth-module
minikube image build -t marketplace-user-service:k8s ../user-module
minikube image build -t marketplace-order-service:k8s ../order-module
minikube image build -t marketplace-payment-service:k8s ../payment-module

bash kubernetes/create-secrets.sh
kubectl apply -R -f kubernetes/
```

### Verify

```bash
kubectl get pods,svc,ingress -n marketplace
kubectl logs deployment/api-gateway -n marketplace
kubectl describe pod -l app=api-gateway -n marketplace
```

### Access
1. Run `minikube tunnel` in a terminal with administrator rights and keep it open.
2. Add `127.0.0.1 marketplace.local` to the hosts file.
3. Send requests to `http://marketplace.local`.

### Self-healing

```bash
kubectl delete pod -l app=user-service -n marketplace
kubectl get pods -n marketplace -w
```