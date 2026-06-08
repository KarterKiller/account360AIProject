public with sharing class Account360Context {

    public class Input {
        @InvocableVariable(label='Account ID' required=true)
        public String accountId;
    }

    public class Output {
        @InvocableVariable(label='CRM Context')
        public String crmContext;
    }

    @InvocableMethod(
        label='Get Account CRM Context'
        description='Returns open opportunities and cases for an Account as formatted text.'
    )
    public static List<Output> getContext(List<Input> inputs) {
        List<Output> results = new List<Output>();
        for (Input inp : inputs) {
            Output out = new Output();
            out.crmContext = buildContext(inp.accountId);
            results.add(out);
        }
        return results;
    }

    private static String buildContext(String accountId) {
        List<Opportunity> opps = [
            SELECT Name, StageName, Amount, CloseDate
            FROM Opportunity
            WHERE AccountId = :accountId AND IsClosed = false
            ORDER BY CloseDate ASC
            LIMIT 10
        ];

        List<Case> cases = [
            SELECT CaseNumber, Subject, Status, Priority
            FROM Case
            WHERE AccountId = :accountId AND IsClosed = false
            ORDER BY CreatedDate DESC
            LIMIT 10
        ];

        String ctx = '';

        if (!opps.isEmpty()) {
            ctx += 'OPPORTUNITÉS OUVERTES (' + opps.size() + ') :\n';
            for (Opportunity o : opps) {
                ctx += '- ' + o.Name
                    + ' | Étape : ' + o.StageName
                    + ' | Montant : ' + (o.Amount != null ? String.valueOf(o.Amount) + ' €' : 'N/A')
                    + ' | Clôture : ' + (o.CloseDate != null ? String.valueOf(o.CloseDate) : 'N/A')
                    + '\n';
            }
        } else {
            ctx += 'OPPORTUNITÉS OUVERTES : aucune.\n';
        }

        ctx += '\n';

        if (!cases.isEmpty()) {
            ctx += 'CASES OUVERTS (' + cases.size() + ') :\n';
            for (Case c : cases) {
                ctx += '- #' + c.CaseNumber
                    + ' | ' + c.Subject
                    + ' | Statut : ' + c.Status
                    + ' | Priorité : ' + c.Priority
                    + '\n';
            }
        } else {
            ctx += 'CASES OUVERTS : aucun.\n';
        }

        return ctx;
    }
}