import { LightningElement, api, wire } from 'lwc';
import { gql, graphql } from 'lightning/uiGraphQLApi';
import generateNextBestActions from '@salesforce/apex/Account360Controller.generateNextBestActions';

export default class Account360Ai extends LightningElement {
    @api recordId;

    account;
    contacts = [];
    opportunities = [];
    cases = [];
    graphqlError;

    aiLoading = false;
    aiError;
    summary;
    healthScore;
    nextBestActions = [];

    @wire(graphql, {
        query: gql`
            query Account360($accountId: ID) {
                uiapi {
                    query {
                        Account(where: { Id: { eq: $accountId } }, first: 1) {
                            edges {
                                node {
                                    Id
                                    Name { value }
                                    Industry { value }
                                    AnnualRevenue { value displayValue }
                                    NumberOfEmployees { value }
                                    Phone { value }
                                    Contacts(first: 25) {
                                        edges {
                                            node {
                                                Id
                                                Name { value }
                                                Title { value }
                                                Email { value }
                                            }
                                        }
                                    }
                                    Opportunities(
                                        where: { IsClosed: { eq: false } }
                                        orderBy: { CloseDate: { order: ASC } }
                                        first: 25
                                    ) {
                                        edges {
                                            node {
                                                Id
                                                Name { value }
                                                StageName { value }
                                                Amount { value displayValue }
                                                CloseDate { displayValue }
                                            }
                                        }
                                    }
                                    Cases(
                                        where: { IsClosed: { eq: false } }
                                        orderBy: { CreatedDate: { order: DESC } }
                                        first: 25
                                    ) {
                                        edges {
                                            node {
                                                Id
                                                CaseNumber { value }
                                                Subject { value }
                                                Status { value }
                                                Priority { value }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        `,
        variables: '$variables'
    })
    graphqlResult({ data, errors }) {
        if (errors) {
            this.graphqlError = errors.map(e => e.message).join(', ');
            return;
        }
        if (!data) return;
        const edges = data.uiapi?.query?.Account?.edges ?? [];
        if (!edges.length) return;
        const node = edges[0].node;
        this.account = {
            Id: node.Id,
            Name: node.Name?.value,
            Industry: node.Industry?.value ?? '—',
            AnnualRevenue: node.AnnualRevenue?.displayValue ?? '—',
            Employees: node.NumberOfEmployees?.value ?? '—'
        };
        this.contacts = (node.Contacts?.edges ?? []).map(e => ({
            Id: e.node.Id,
            Name: e.node.Name?.value,
            Title: e.node.Title?.value ?? '—',
            Email: e.node.Email?.value ?? '—'
        }));
        this.opportunities = (node.Opportunities?.edges ?? []).map(e => ({
            Id: e.node.Id,
            Name: e.node.Name?.value,
            Stage: e.node.StageName?.value ?? '—',
            Amount: e.node.Amount?.displayValue ?? '—',
            AmountRaw: e.node.Amount?.value ?? 0,
            CloseDate: e.node.CloseDate?.displayValue ?? '—'
        }));
        this.cases = (node.Cases?.edges ?? []).map(e => ({
            Id: e.node.Id,
            CaseNumber: e.node.CaseNumber?.value,
            Subject: e.node.Subject?.value ?? '—',
            Status: e.node.Status?.value ?? '—',
            Priority: e.node.Priority?.value ?? '—'
        }));
    }

    get variables() { return { accountId: this.recordId }; }

    // --- Dynamic health class applied to root container ---
    get rootClass() {
        const h = (this.healthScore || '').toLowerCase();
        if (h === 'at risk' || h === 'à risque') return 'a360-root a360--risk';
        if (h === 'growth' || h === 'croissance') return 'a360-root a360--growth';
        if (h === 'healthy' || h === 'sain') return 'a360-root a360--healthy';
        return 'a360-root';
    }

    get healthIcon() {
        const h = (this.healthScore || '').toLowerCase();
        if (h === 'at risk' || h === 'à risque') return '⚠';
        if (h === 'growth' || h === 'croissance') return '↑';
        if (h === 'healthy' || h === 'sain') return '✓';
        return '○';
    }


    // --- KPI getters ---
    get contactCount()  { return this.contacts.length; }
    get openOppCount()  { return this.opportunities.length; }
    get openCaseCount() { return this.cases.length; }
    get hasContacts()   { return this.contacts.length > 0; }
    get hasOpps()       { return this.opportunities.length > 0; }
    get hasCases()      { return this.cases.length > 0; }
    get hasAiResult()   { return !!(this.summary || this.nextBestActions.length); }

    get pipelineValue() {
        const total = this.opportunities.reduce((s, o) => s + (Number(o.AmountRaw) || 0), 0);
        return new Intl.NumberFormat('fr-FR', {
            style: 'currency', currency: 'EUR', maximumFractionDigits: 0
        }).format(total);
    }

    // --- AI invocation ---
    async handleGenerateAI() {
        this.aiLoading = true;
        this.aiError = undefined;
        this.summary = undefined;
        this.healthScore = undefined;
        this.nextBestActions = [];
        try {
            const raw = await generateNextBestActions({ accountId: this.recordId });
            const parsed = JSON.parse(raw.replace(/```json|```/g, '').trim());
            this.summary = parsed.summary;
            this.healthScore = parsed.healthScore;
            this.nextBestActions = (parsed.nextBestActions ?? []).map((a, i) => ({
                id: `nba-${i}`, ...a
            }));
        } catch (e) {
            this.aiError = e?.body?.message || e?.message || 'Génération IA échouée.';
        } finally {
            this.aiLoading = false;
        }
    }
}