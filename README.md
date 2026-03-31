# Metrics, Logs, and Traces
Observability is critical for monitoring the health, performance, and behavior of applications running in Kubernetes.

## Metrics
Metrics are quantitative measurements (e.g., CPU %, Memory usage, Request rate).

### Metrics Server
A cluster-wide aggregator of resource usage data. It collects metrics from Kubelets and exposes them via the Metrics API.

### Monitoring with Prometheus and Grafana
- **Prometheus**: A monitoring system and time-series database. It pulls metrics from targets at given intervals using a "Pull Model".
- **Grafana**: A visualization tool used to create dashboards from Prometheus data.

> [!NOTE]
> Prometheus is often installed using the `kube-prometheus-stack` Helm chart, which includes Grafana, Alertmanager, and Node Exporter.

## Logs
Logs are records of events that happen within your application or the cluster.

### Centralized Logging (Loki / EFK)
Kubernetes doesn't provide a built-in centralized logging solution. Common stacks include:
- **Loki**: Optimized for Kubernetes, uses the same labels as Prometheus. Highly efficient and cost-effective.
- **EFK (Elasticsearch, Fluentd, Kibana)**: A powerful, widely used logging stack.
    - **Fluentd**: Collects and forwards logs from nodes.
    - **Elasticsearch**: Stores and indexes logs.
    - **Kibana**: Visualizes logs.

```shell
# Check logs for a specific pod
kubectl logs <pod-name>
```

## Traces
Distributed Tracing tracks the path of a request as it travels through different microservices.

### Jaeger
Jaeger is an open-source, end-to-end distributed tracing system. It helps monitor and troubleshoot complex microservice environments by providing:
- Distributed context propagation.
- Distributed transaction monitoring.
- Root cause analysis.

### SigNoz
SigNoz is an open-source observability platform that provides a unified interface for metrics, logs, and traces. It is built on top of OpenTelemetry and provides:
- Application performance monitoring (APM).
- Powerful filtering and search across all data types.
- Alerting based on metrics or trace data.

---

## Hands-on Practice

We will use a sample application that is pre-configured to export metrics, logs, and traces.

### Practice 0: Deploying an Observability-Ready Sample App

Before deploying the sample application, we need to set up the OTLP endpoint that the application will use to export its traces. We will use SigNoz, which provides an OTLP-compatible collector out of the box.

#### Step 1: Setup OTLP Endpoint (SigNoz)
```bash
helm repo add signoz https://charts.signoz.io
helm repo update
```

Find a storage class to use in your cluster:
```shell
kubectl get storageclass
```

Create a `signoz-values.yaml` file that will contain the configuration for the chart. Here is a minimal example to get started:
```yaml
global:
  storageClass: <storage-class>

clickhouse:
  installCustomStorageClass: true
```

Install Signoz:
```shell
helm install signoz signoz/signoz \
   --namespace signoz --create-namespace \
   --wait \
   --timeout 1h \
   -f values.yaml
```

#### Step 2: Deploy the Sample Application
This application uses the SigNoz sample app image, which is compatible with Prometheus (via annotations), OpenObserve (via fluent-bit logs), and SigNoz (via OpenTelemetry).

The OpenTelemetry Demo is a microservice-based distributed system intended to illustrate the implementation of OpenTelemetry in a near real-world environment.

Create a `sample-app-values.yaml` file that will contain the configuration for the chart and send it to your SigNoz installation:

```yaml
# sample-app-values.yaml
default:
  env:
    - name: OTEL_SERVICE_NAME
      valueFrom:
        fieldRef:
          apiVersion: v1
          fieldPath: "metadata.labels['app.kubernetes.io/component']"
    - name: OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE
      value: cumulative
    - name: OTEL_RESOURCE_ATTRIBUTES
      value: 'service.name=$(OTEL_SERVICE_NAME),service.namespace=opentelemetry-demo,service.version={{ .Chart.appVersion }}'
    - name: OTEL_COLLECTOR_NAME
      value: signoz-otel-collector.<namespace>.svc.cluster.local
```

Install OpenTelemetry Demo:
```shell
cd manifest/signoz/sample-app
bash ./install.sh
```

---

## Practice 1: Industry-Standard Monitoring (Prometheus & Grafana)

We will use Helm to install the industry-standard monitoring stack.

### 1. Install Helm (if not already)
```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

### 2. Add Prometheus Community Repo
```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
```

### 3. Install Kube-Prometheus-Stack
This installs Prometheus, Grafana, and several exporters.
```bash
helm install monitoring prometheus-community/kube-prometheus-stack --create-namespace --namespace monitoring
```

### 4. Access Grafana
```bash
# Get the admin password:
kubectl get secret --namespace monitoring monitoring-grafana -o jsonpath="{.data.admin-password}" | base64 --decode ; echo

# Port-forward to access UI:
kubectl port-forward deployment/monitoring-grafana 3000:3000 -n monitoring
```
Access `http://localhost:3000` with username `admin` and the password retrieved above.

---

## Practice 3: Log Monitoring (OpenObserve & Fluent Bit)

OpenObserve is a high-performance observability tool, and Fluent Bit is its lightweight log forwarder.

### 1. Step 1: Install OpenObserve
```bash
helm repo add openobserve https://charts.openobserve.ai
helm repo update

helm install openobserve openobserve/openobserve-standalone --create-namespace --namespace logging
```

### 2. Step 2: Access OpenObserve UI
```bash
# Port-forward:
kubectl port-forward svc/openobserve-openobserve-standalone 5080:5080 -n logging
```
Open `http://localhost:5080` and log in, email: `root@example.com` and pass: `Complexpass#123`.

### 3. Step 3: Configure Fluent Bit to send logs
Create a configuration for Fluent Bit to forward Kubernetes logs to OpenObserve.
```yaml
# fluent-bit-values.yaml
### FLUENTBIT GLOBAL ###
deployment:
  enable: false
daemonsets:
  enable: true

namespace: logging
image: fluent/fluent-bit:1.6.10
serviceAccount: fluent-bit

## CHANGE gracePeriod FOR RESTART POD 
gracePeriod: "35"
 
#env:
#  - name: FLUENT_ELASTICSEARCH_HOST
#    value: <FLUENT_ELASTICSEARCH_HOST>
#  - name: FLUENT_ELASTICSEARCH_PORT
#    value: '9400'

resources:
  limits:
    memory: 200Mi
  # requests:
  #   memory: 200Mi

tolerations:
  - key: node-role.kubernetes.io/master
    operator: Exists
    effect: NoSchedule
  - operator: Exists
    effect: NoExecute
  - operator: Exists
    effect: NoSchedule

service:
  ports: [
    {
      port: 2020,
      protocol: TCP,
    }
  ]

##########==CONFIGMAP==#########

configmap:
  filter-kubernetes.conf: |
    [FILTER]
        Name                kubernetes
        Match               kube.*
        Kube_URL            https://kubernetes.default.svc.cluster.local:443
        Merge_Log           On
        K8S-Logging.Parser  On
  fluent-bit.conf: |
    [SERVICE]
        Flush         1
        Log_Level     info
        Daemon        off
        Parsers_File  parsers.conf
        storage.path              /mnt/fluentbit-storage/flb-storage/
        storage.sync              normal
        storage.checksum          off
        storage.backlog.mem_limit 10M

    @INCLUDE input-kubernetes.conf
    @INCLUDE filter-kubernetes.conf
    @INCLUDE output-elasticsearch.conf
  input-kubernetes.conf: |
    [INPUT]
        Name              tail
        Tag               kube.*
        Path              /var/log/containers/*<YOUR_POD_NAME>*.log
        Parser            cri
        DB                /var/log/flb_kube.db
        Mem_Buf_Limit     100MB
        Ignore_Older      3d
        Skip_Long_Lines   On
        Refresh_Interval  30
  output-elasticsearch.conf: |
    [OUTPUT]
        Name http
        Match *
        URI /api/default/<YOUR_STREAM_NAME>/_json
        Host openobserve-openobserve-standalone.logging
        Port 5080
        tls Off
        Format json
        Json_date_key    _timestamp
        Json_date_format iso8601
        HTTP_User <ROOT_USER_EMAIL>
        HTTP_Passwd <ROOT_USER_PASSWORD_BASE64>
        compress gzip
```
Replace `<YOUR_POD_NAME>`, `<YOUR_STREAM_NAME>`, `<ROOT_USER_EMAIL>`, and `<ROOT_USER_PASSWORD_BASE64>` with your actual values. 

```bash
helm repo add fluent https://fluent.github.io/helm-charts
helm repo update

helm install fluent-bit fluent/fluent-bit -f fluent-bit-values.yaml -n observability
```

### 4. Step 4: Verify Logs
Go to the OpenObserve UI -> **Streams** -> **k8s** to see logs from your `sample-app` appearing in real-time.

---
## Summary Table

| Feature | Tool / Solution | Level | Purpose |
|---------|-----------------|-------|---------|
| **Metrics** | Prometheus / Grafana | System | Long-term monitoring & Visualization |
| **Logs** | Loki / EFK | System | Centralized log management & Search |
| **Traces** | Jaeger | Application | Tracking request flow across services |
| **All-in-one** | SigNoz | Application & System | Unified Metrics, Logs, and Traces (OTel based) |

---

# Advanced Kubernetes: KEDA, FaaS, and Knative
---
This guide covers advanced Kubernetes concepts for autoscaling, serverless (FaaS), and event-driven architectures.

## KEDA (Kubernetes Event-driven Autoscaling)

KEDA is a single-purpose and lightweight component that can be added into any Kubernetes cluster. KEDA works alongside standard Kubernetes components like the Horizontal Pod Autoscaler and can extend functionality without overwriting or duplication.

### Installation

<details open>
<summary><b><font size="4">Using Helm</font></b></summary>
<p>

1. Add Helm repo:
    ```shell
    helm repo add kedacore https://kedacore.github.io/charts
    ```
2. Update Helm repo:
    ```shell
    helm repo update
    ```
3. Install KEDA:
    ```shell
    kubectl create namespace keda
    helm install keda kedacore/keda --namespace keda
    ```

KEDA CRDS will available in the cluster after helm installation.
- `scaledobjects.keda.sh`
- `scaledjobs.keda.sh`
- `triggerauthentications.keda.sh`
- `clustertriggerauthentications.keda.sh`

These custom resources allow you to link an event source (along with its authentication) to a Deployment, Custom Resource, StatefulSet, or Job for scaling purposes.

- ScaledObjects represent the desired mapping between an event source (e.g., Rabbit MQ) and the Kubernetes Deployment, StatefulSet, or any custom resource that defines /scales a subresource.
- ScaledJobs represent the mapping between the event source and Kubernetes Job.
- ScaledObject/ScaledJob may also make reference to a TriggerAuthentication or ClusterTriggerAuthentication, containing the necessary authentication configurations or secrets for monitoring the event source.
</p>
</details>

### Core Concepts

| Component | Description |
|-----------|-------------|
| **ScaledObject** | Custom Resource (CRD) that defines how KEDA should scale your application and what triggers to use. |
| **Scaler** | Responsible for fetching metrics from external sources (e.g., RabbitMQ, Prometheus, Azure Queue). |
| **Metrics Adapter** | Presents metrics from Scalers to the Horizontal Pod Autoscaler. |

### Setup Target Deployment
Let's set up nginx deployment using the below manifests.
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
  labels:
    app: nginx
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:1.14.2
        ports:
        - containerPort: 80
        resources:
          Requests:
            Cpu: “0.5”
            memory: “200Mi”
---
apiVersion: v1
kind: Service
metadata:
  name: nginx
spec:
  selector:
    app: nginx
  type: ClusterIP
  ports:
    - protocol: TCP
      port: 80
      targetPort: 80
```

Now, let's create a ScaledObject to scale the deployment based on the number of requests with this manifest.

#### CPU ScaledObject
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: cpu-scaledobject
  namespace: default
spec:
  maxReplicaCount: 5
  minReplicaCount: 1
  scaleTargetRef:
    name: nginx
  triggers:
  - type: cpu
    metricType: Utilization
    metadata:
      value: "50"
```

#### Prometheus ScaledObject
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: nginx-deployment-memory
  namespace: default
spec:
  scaleTargetRef:
    name: nginx
  pollingInterval: 30   # Must be seconds
  minReplicaCount: 2
  maxReplicaCount: 3
  triggers:
  - type: prometheus
    metadata:
      serverAddress: http://prometheus-server.prometheus.svc.cluster.local:9090
      metricName: pod_memory_percentage_usage_nginx
      threshold: "30"
      query: sum(
        round(
          max by (pod) (
            max_over_time(container_memory_usage_bytes{namespace="default",pod=~"nginx.*"}[1m])
          )
          / on (pod) (
            max by (pod) (
              kube_pod_container_resource_limits{namespace="default",pod=~"nginx.*",resource="memory"}
            )
          )
          * 100, 0.01
        )
      )
```

#### Cron ScaledObject
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: nginx-cron-scaledobject
  namespace: default
spec:
  scaleTargetRef:
    kind: Deployment
    name: nginx-deployment
  pollingInterval: 30
  triggers:
  - type: cron
    metadata:
      desiredReplicas: "2"
      start: "0 0 * * *"
      end: "0 6 * * *"
      timezone: Asia/Jakarta
```

#### Combined ScaledObject
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: nginx-cron-scaledobject
  namespace: default
spec:
  scaleTargetRef:
    kind: Deployment
    name: nginx-deployment
  pollingInterval: 30
  triggers:
    - type: cron
      metadata:
        desiredReplicas: "30"
        start: "0 0 * * *"
        end: "0 6 * * *"
        timezone: Europe/London
    - type: cpu
      metadata:
        value: "90"
    - type: memory
      metadata:
        value: "80"
```


### Example: Scaling a Deployment with Prometheus

```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: prometheus-scaledobject
  namespace: default
spec:
  scaleTargetRef:
    name: my-deployment
  triggers:
  - type: prometheus
    metadata:
      serverAddress: http://prometheus-server.monitoring.svc.cluster.local
      metricName: http_requests_total
      threshold: "100"
      query: "sum(rate(http_requests_total{job=\"my-service\"}[1m]))"
```

---

## FaaS (Function as a Service)

FaaS allows you to run code (functions) in response to events without managing infrastructure. We will look at **OpenFaaS** and **Knative**.

### OpenFaaS

OpenFaaS makes it easy to turn any code into a serverless function that runs on Kubernetes.

#### Installation

There is two method to install OpenFaas, with `arkade` and `helm`. For this excercise we will use `helm`.

1. Create new namespace:
    ```shell
    kubectl apply -f https://raw.githubusercontent.com/openfaas/faas-netes/master/namespaces.yml
    ```
2. Deploy OpenFaaS using Helm:
    ```shell
    helm repo add openfaas https://openfaas.github.io/faas-netes/
    helm repo update

    helm upgrade openfaas --install openfaas/openfaas \
        --namespace openfaas \
        --set functionNamespace=openfaas-fn \
        --set generateBasicAuth=true
    ```
3. Retrieve the OpenFaas credentials.
```shell
PASSWORD=$(kubectl -n openfaas get secret basic-auth -o jsonpath="{.data.basic-auth-password}" | base64 --decode) && \
echo "OpenFaaS admin password: $PASSWORD"
```

4. Setup the SSL certificate for OpenFaaS gateway
```shell
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout openfaas-gateway.key -out openfaas-gateway.crt \
    -subj "/CN=openfaas-gateway.internal.com/O=openfaas"

kubectl create secret tls tls-secret-openfaas-gateway \
    --namespace openfaas \
    --key openfaas-gateway.key \
    --cert openfaas-gateway.crt
```

5. Lastly, we create Ingress Resource for OpenFaaS API Gateway
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: openfaas-gateway
  namespace: openfaas
  annotations:
    kubernetes.io/ingress.class: "nginx"
spec:
  rules:
    - host: openfaas-gateway.internal.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service: 
                name: gateway
                port: 
                  name: http
  tls:
    - hosts:
        - openfaas-gateway.internal.com
      secretName: tls-secret-openfaas-gateway
```

#### Deploying a Function

Before we deploy a function, we need to install `faas-cli`. You can install it using the below command.

1. Install faas-cli:
```shell
curl -sSL https://cli.openfaas.com | sudo -E sh
```

There is two method to deploy a function, using faas-cli template and using function yaml.

- Using faas-cli
```shell
# Pull templates
faas-cli template pull

# List available templates
faas-cli template store list

# Create new function
faas-cli new hello-world --lang python3-flask

# Build function (if container runtime is using docker )
faas-cli build -f stack.yaml

# Build function (if container runtime is using containerd )
faas-cli build -f stack.yaml --shrinkwrap
cd build/hello-world/
curl -sSL https://github.com/containerd/nerdctl/releases/download/v2.2.2/nerdctl-full-2.2.2-linux-amd64.tar.gz | sudo tar -C /usr/local -xzf -

buildkitd --debug --root /var/lib/buildkit &
nerdctl build -t {DOCKER_REPO}/hello-world:latest .

# Makesure you already login to your container registry
## For Docker
docker login 
## For Containerd
nerdctl login

# Push to registry
faas-cli push -f stack.yaml

# Deploy function
faas-cli deploy -f stack.yml

# Or build, push, and deploy in one command
faas-cli up -f stack.yml
```

- Using function yaml
```yaml
# hello-world.yml
version: 1.0
provider:
  name: openfaas
  gateway: https://openfaas.example.com

functions:
  hello-world:
    lang: python3
    handler: ./hello-world
    image: registry.example.com/hello-world:latest
    
    # Scaling
    labels:
      com.openfaas.scale.min: "1"
      com.openfaas.scale.max: "10"
      com.openfaas.scale.factor: "20"
      com.openfaas.scale.zero: "true"
      com.openfaas.scale.zero-duration: "15m"
      
    # Timeouts
    environment:
      read_timeout: "60s"
      write_timeout: "60s"
      exec_timeout: "60s"
      
    # Secrets
    secrets:
      - api-key
      
    # Constraints
    constraints:
      - "node.platform.os == linux"
      
    # Resources
    requests:
      cpu: 50m
      memory: 64Mi
    limits:
      cpu: 200m
      memory: 128Mi
```

2. Create a Custom Python Function
First, we're going to pull one of the official OpenFaaS templates for Python. I've decided to use the python3-flask template here, which provides a Lambda-like API.
```shell
faas-cli template store pull python3-flask
```
This template can now be used to create a new function:
```shell
faas-cli new --lang python3-flask hello-python
```

3. Inside the hello-python directory created by this command, edit the file hello-python/handler.py. This is the actual function handler.
```python
def handle(req):
    """handle a request to the function
    Args:
        req (str): request body
    """

    response = f"Hello! You said: {req}"
    return response
```
The handler assumes that the request payload is a name and returns a greeting with this name. Next up, open the file `stack.yaml`, where the function deployment is defined:
```yaml
version: 1.0
provider:
  name: openfaas
  gateway: http://127.0.0.1:8080 #Change this with your openfaas gateway
functions:
  hello-python:
    lang: python3-flask
    handler: ./hello-python
    image: ariyant/hello-python:latest
```

Alternatively, you can deploy your function with custom replicas, resources, and an `imagePullSecret` to pull images from a private registry:
```yaml
# stack.yaml
version: 1.0
provider:
  name: openfaas
  gateway: http://127.0.0.1:8080 #Change this with your openfaas gateway
functions:
  hello-python:
    lang: python3-flask
    handler: ./hello-python
    image: my-private-registry.internal.com/hello-python:latest
    
    # Custom replicas (scaling)
    labels:
      com.openfaas.scale.min: "2"
      com.openfaas.scale.max: "5"
      
    # Custom resources
    requests:
      cpu: 50m
      memory: 64Mi
    limits:
      cpu: 200m
      memory: 128Mi
      
    # Image pull secret
    annotations:
      com.openfaas.image.pullSecret: "my-registry-secret"
```

If you not yet setup the ingress to openfaas gateway, you can use this command to access it:
```shell
kubectl port-forward -n openfaas svc/gateway 8080:8080 &
```

4. Build and Publish the Function
The penultimate step is to build the function, creating a corresponding Docker image:
```shell
faas-cli build -f stack.yaml
```
The command builds a Docker image into your local Docker library, which can then be used locally or pushed into a remote Docker registry. Each change of your function requires a new `faas-cli build` command to be issued.

When it comes to continuous integration and delivery you can use the faas-cli tool on your build server to build and deploy your code using the built-in commands.

```shell
faas-cli build -f stack.yaml --shrinkwrap
```

5. Pushing the Image to a Registry
```shell
faas-cli push -f stack.yaml
```

6. Finally, deploy the function to OpenFaaS. This will print the URL of the deployed function — you can use this URL to invoke the function locally, or you can invoke the function via the UI.
```shell
faas-cli login --password $PASSWORD
faas-cli deploy -f stack.yaml
```

7. Invoking the function using curl works as follows, with "Alice" being the request payload:
```shell
curl http://openfaas-gateway.internal.com/function/print-name -d "Alice"
```

Expected response:
```shell
Hello Alice
```
---