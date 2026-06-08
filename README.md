# Account 360 AI — LWC + GraphQL + Agentforce + MuleSoft

![Salesforce](https://img.shields.io/badge/Salesforce-LWC-00A1E0?style=flat&logo=salesforce)
![Agentforce](https://img.shields.io/badge/Agentforce-Prompt_Builder-1AAF40?style=flat)
![MuleSoft](https://img.shields.io/badge/MuleSoft-CloudHub-0066CC?style=flat)
![API](https://img.shields.io/badge/API-data.gouv.fr_%7C_NewsAPI-6B7280?style=flat)

---

🇫🇷 [Français](#français) · 🇬🇧 [English](#english)

---

## Français

### À propos

Composant Lightning Web Component déployé sur une page Account Salesforce. Il agrège en temps réel les données CRM internes, les données légales officielles (registre français, SIRENE) et les actualités récentes via MuleSoft, puis génère un score de santé et des next-best-actions contextuelles grâce à Agentforce.

**Ce que le LLM reçoit :**
- Données Salesforce : opportunités ouvertes, cases ouverts, contacts (GraphQL, zéro Apex)
- Données légales : SIREN, statut, dirigeants, code NAF (API officielle data.gouv.fr)
- Actualités récentes : 5 articles filtrés par nom de société (NewsAPI)

**Ce qu'il produit :**
- Un score de santé dynamique — `Healthy` / `Growth` / `At risk` — avec un indicateur visuel glossy et animé
- Un résumé de la relation commerciale
- 3 next-best-actions priorisées, ancrées sur les données réelles

---

### Captures d'écran

**Vue KPI + données chargées via GraphQL**

![KPI View](assets/screenshot-1-kpis.png)

**Score AT RISK — indicateur rouge animé**

![At Risk](assets/screenshot-2-risk.png)

**Score GROWTH — indicateur vert brillant**

![Growth](assets/screenshot-3-growth.png)

**Score HEALTHY — indicateur bleu**

![Healthy](assets/screenshot-4-healthy.png)

---

### Architecture

```
┌─────────────────────────────────────────────────────────┐
│  account360Ai (LWC — page Account Salesforce)            │
│                                                          │
│  @wire(graphql) ──► UI API                               │
│    Account + Contacts + Opportunités + Cases (1 requête) │
│                                                          │
│  handleGenerateAI() ──► @AuraEnabled Apex                │
└───────────────────────────┬─────────────────────────────┘
                             │
              ┌──────────────▼──────────────┐
              │  Account360Controller.cls    │
              │  ├─ SOQL (opps + cases)      │
              │  └─ HTTP callout MuleSoft    │
              └──────────────┬──────────────┘
                             │
         ┌───────────────────▼───────────────────┐
         │  account-enrichment-api (CloudHub)     │
         │  ├─ GET recherche-entreprises.api.gouv │
         │  └─ GET NewsAPI /v2/everything         │
         └───────────────────┬───────────────────┘
                             │
              ┌──────────────▼──────────────┐
              │  Prompt Template (Flex)      │
              │  Account_Next_Best_Action    │
              │  ConnectApi.EinsteinLLM      │
              └─────────────────────────────┘
```

---

### Stack technique

| Couche | Technologie |
|---|---|
| Front | LWC · GraphQL wire adapter (`lightning/uiGraphQLApi`) |
| IA | Agentforce · Prompt Builder Flex · `ConnectApi.EinsteinLLM` |
| Intégration | MuleSoft Anypoint Studio · CloudHub · DataWeave |
| APIs externes | API Recherche Entreprises (data.gouv.fr) · NewsAPI |
| Back | Apex with sharing · SOQL · HTTP Callout |
| Tests | Apex Test · `IPromptInvoker` stub injectable |

---

### Installation

#### Prérequis
- Org Salesforce avec Einstein / Agentforce activé (Prompt Builder visible dans Setup)
- Anypoint Platform account (MuleSoft CloudHub)
- Clé API NewsAPI (gratuit — [newsapi.org](https://newsapi.org))

#### 1 — Déployer Salesforce

```bash
git clone https://github.com/KarterKiller/account360-agentforce
cd account360-agentforce
sf project deploy start -d force-app -o <votre_org>
```

#### 2 — Déployer MuleSoft sur CloudHub

```bash
git clone https://github.com/KarterKiller/account-enrichment-api
# Ouvrir dans Anypoint Studio
# Configurer src/main/resources/properties.yaml avec votre clé NewsAPI
# Deploy to CloudHub via Studio ou Maven
```

#### 3 — Remote Site Setting

Setup → Remote Site Settings → New :
```
https://<votre-app>.cloudhub.io
```

#### 4 — Créer le Prompt Template

Setup → Prompt Builder → New Prompt Template :
- Type : Flex
- API Name : `Account_Next_Best_Action`
- Ressource 1 : `account` (Object → Account)
- Ressource 2 : `context` (Text)

Voir le prompt complet dans [`docs/prompt-template.md`](docs/prompt-template.md).

#### 5 — Ajouter le composant

Page Account → Edit Page → glisser **Account 360 AI** → Activate.

---

## English

### About

A Lightning Web Component on a Salesforce Account record page. It aggregates real-time internal CRM data, official legal data from the French business registry (SIRENE), and recent news via MuleSoft, then generates a health score and contextual next-best-actions using Agentforce.

**What the LLM receives:**
- Salesforce data: open opportunities, open cases, contacts (GraphQL, zero Apex for data fetching)
- Legal data: SIREN, status, executives, NAF code (official data.gouv.fr API)
- Recent news: 5 articles filtered by company name (NewsAPI)

**What it produces:**
- A dynamic health score — `Healthy` / `Growth` / `At risk` — with a glossy animated visual indicator
- A commercial relationship summary
- 3 prioritized next-best-actions grounded in real data

---

### Screenshots

**KPI view + GraphQL data**

![KPI View](assets/screenshot-1-kpis.png)

**AT RISK score — animated red indicator**

![At Risk](assets/screenshot-2-risk.png)

**GROWTH score — glossy green indicator**

![Growth](assets/screenshot-3-growth.png)

**HEALTHY score — blue indicator**

![Healthy](assets/screenshot-4-healthy.png)

---

### Technical Stack

| Layer | Technology |
|---|---|
| Frontend | LWC · GraphQL wire adapter (`lightning/uiGraphQLApi`) |
| AI | Agentforce · Prompt Builder Flex · `ConnectApi.EinsteinLLM` |
| Integration | MuleSoft Anypoint Studio · CloudHub · DataWeave |
| External APIs | Recherche Entreprises (data.gouv.fr) · NewsAPI |
| Backend | Apex with sharing · SOQL · HTTP Callout |
| Testing | Apex Test · injectable `IPromptInvoker` stub |

---

### Installation

#### Prerequisites
- Salesforce org with Einstein / Agentforce enabled (Prompt Builder visible in Setup)
- Anypoint Platform account (MuleSoft CloudHub)
- NewsAPI key (free — [newsapi.org](https://newsapi.org))

#### 1 — Deploy Salesforce

```bash
git clone https://github.com/KarterKiller/account360-agentforce
cd account360-agentforce
sf project deploy start -d force-app -o <your_org>
```

#### 2 — Deploy MuleSoft to CloudHub

```bash
git clone https://github.com/KarterKiller/account-enrichment-api
# Open in Anypoint Studio
# Configure src/main/resources/properties.yaml with your NewsAPI key
# Deploy to CloudHub via Studio or Maven
```

#### 3 — Remote Site Setting

Setup → Remote Site Settings → New:
```
https://<your-app>.cloudhub.io
```

#### 4 — Create the Prompt Template

Setup → Prompt Builder → New Prompt Template:
- Type: Flex
- API Name: `Account_Next_Best_Action`
- Resource 1: `account` (Object → Account)
- Resource 2: `context` (Text)

See the full prompt in [`docs/prompt-template.md`](docs/prompt-template.md).

#### 5 — Add the component

Account Page → Edit Page → drag **Account 360 AI** → Activate.

---

### Author

**Karim** — Salesforce Developer & Integration Specialist  
PD1 · Agentforce Specialist · MuleSoft  
[GitHub](https://github.com/KarterKiller) 

---

> Built as a portfolio piece demonstrating Salesforce LWC + Agentforce + MuleSoft orchestration.
> The health score combines internal CRM signals with real-time external data — something no static scoring rule can replicate.