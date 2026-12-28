# TLS Setup Tutorial for Spring Boot Application

![Flow](./diagrams/certs-SSL_TLS_Certificate_Chain_Generation_Flow.png)

This guide explains how to implement a manual **Chain of Trust** (Root CA → Intermediate CA → Entity) for a Spring Boot application. This setup mimics a professional Public Key Infrastructure (PKI) environment.

## 📁 Files & Architecture

### Certificate Generation Infrastructure

* **`scripts/cert-chain.sh`**: Interactive script that generates the keys, CSRs, certificates, full chain, and PKCS#12 bundle.
* **`scripts/root.conf`**: Configures the Root CA identity and its ability to sign subordinate authorities.
* **`scripts/intermediate.conf`**: Defines constraints for the Intermediate CA, such as the `pathlen` (limiting the chain length).
* **`scripts/server.conf`**: Specifies Subject Alternative Names (SAN) for `localhost`, essential for modern browser validation.

### Spring Boot Integration

* **`src/main/resources/application.yaml`**: Configures the Servlet container to use the generated PKCS#12 bundle.
* **Environment variable**: `SERVER_SSL_KEY_STORE_PASSWORD` must contain the PKCS#12 export password.

---

## 🔐 The `cert-chain.sh` Workflow

The script executes a four-step cryptographic process to build a trusted path.

```bash
cd scripts
chmod +x cert-chain.sh
./cert-chain.sh
```

### 1. Root CA (The Anchor)

* **Action**: Generates an EC P-384 private key and a self-signed SHA-384 X.509 certificate.
* **Validity**: 3650 days (10 years).
* **Security**: Encrypts `tls-demo-rootCA.key` with AES-256-CBC using the Root CA passphrase.
* **Output**: `output/root/tls-demo-rootCA.key` and `output/root/tls-demo-rootCA.crt`.

### 2. Intermediate CA (The Signer)

* **Action**: Creates an EC P-384 key and SHA-384 CSR, then signs it with the Root CA.
* **Purpose**: Acts as the operational authority so the Root key can remain "offline".
* **Validity**: 1825 days (5 years).
* **Constraint**: `basicConstraints = critical, CA:true, pathlen:0`.
* **Output**: `output/intermediate/intermediate.key`, `output/intermediate/intermediate.csr`, and `output/intermediate/intermediate.crt`.

### 3. Server Certificate (The Identity)

* **Action**: Generates an EC P-384 key and SHA-384 CSR, then signs it with the Intermediate CA.
* **Validity**: 90 days.
* **Scope**: Validates `localhost` and `127.0.0.1` via the `v3_server_req` extensions.
* **Output**: `output/server/server.key`, `output/server/server.csr`, and `output/server/server.crt`.

### 4. Bundling (The Delivery)

* **Action**: Concatenates `server.crt` and `intermediate.crt` into `fullchain.crt`.
* **Conversion**: Exports the chain, server private key, and `server` alias into `fullchain.p12`.
* **Output**: `output/fullchain.crt` and `output/fullchain.p12`.

The script prompts separately for the Root CA key passphrase, Intermediate CA key passphrase, server key passphrase, and PKCS#12 export passphrase. Keep these passphrases separate and do not commit them to source control.

---

## ⚙️ Application Configuration

### 1. Keystore Setup

Move the generated bundle from the `scripts` directory to the application resources:

```bash
cp output/fullchain.p12 ../src/main/resources/keys/
```

Set `SERVER_SSL_KEY_STORE_PASSWORD` to the PKCS#12 export passphrase:

```bash
export SERVER_SSL_KEY_STORE_PASSWORD='your-keystore-export-passphrase'
```

The application uses:

* HTTPS port: `8443`
* TLS protocol: `TLSv1.3`
* Keystore type: `PKCS12`
* Keystore path: `classpath:keys/fullchain.p12`
* Key alias: `server`

### 2. Trust the Root

For your browser to trust the application, import `scripts/output/root/tls-demo-rootCA.crt` into the system trust store:

* **Windows**: Import into **Trusted Root Certification Authorities**.
* **macOS**: Import into the **System** keychain.
* **Linux**:

  ```bash
  sudo cp output/root/tls-demo-rootCA.crt /usr/local/share/ca-certificates/tls-demo-rootCA.crt
  sudo update-ca-certificates
  ```

---

## 📋 Certificate Files Reference

| File | Type | Secret? | Destination |
| --- | --- | --- | --- |
| **`output/root/tls-demo-rootCA.key`** | EC P-384 private key | **YES** | Secure Offline Storage |
| **`output/root/tls-demo-rootCA.crt`** | Root X.509 certificate | NO | Client OS Trust Store |
| **`output/intermediate/intermediate.key`** | EC P-384 private key | **YES** | Secure Offline Storage |
| **`output/intermediate/intermediate.crt`** | Intermediate X.509 certificate | NO | Bundled in Full Chain |
| **`output/server/server.key`** | EC P-384 private key | **YES** | Web Server / Keystore |
| **`output/server/server.crt`** | Server X.509 certificate | NO | Bundled in Full Chain |
| **`output/fullchain.crt`** | Server + intermediate chain | NO | Reference / Debugging |
| **`output/fullchain.p12`** | PKCS#12 bundle | **YES** | `src/main/resources/keys/fullchain.p12` |

## 🔍 Verification

Once the app is running on `https://localhost:8443`, verify the chain:

```bash
openssl s_client -connect localhost:8443 -showcerts

```

You should see a depth of **2**, tracing back from the server to your custom Root CA.
