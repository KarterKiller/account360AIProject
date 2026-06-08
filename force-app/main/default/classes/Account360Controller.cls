public with sharing class Account360Controller {

    private static final String TEMPLATE_API_NAME = 'Account_Next_Best_Action';
    private static final String MULESOFT_ENDPOINT =
        'https://account-enrichment-api-lxelir.5sc6y6-1.usa-e2.cloudhub.io/enrich-account';

    public interface IPromptInvoker {
        String invoke(String templateApiName, ConnectApi.EinsteinPromptTemplateGenerationsInput input);
    }

    public class PromptInvoker implements IPromptInvoker {
        public String invoke(String templateApiName, ConnectApi.EinsteinPromptTemplateGenerationsInput input) {
            ConnectApi.EinsteinPromptTemplateGenerationsRepresentation output =
                ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate(templateApiName, input);
            if (output == null || output.generations == null || output.generations.isEmpty()) {
                throw new Account360Exception('Aucune génération renvoyée.');
            }
            return output.generations[0].text;
        }
    }

    @TestVisible
    private static IPromptInvoker invoker = new PromptInvoker();

    @AuraEnabled
    public static String generateNextBestActions(String accountId) {
        if (String.isBlank(accountId)) {
            throw new AuraHandledException('Account Id manquant.');
        }
        try {
            // --- Récupère le nom du compte ---
            Account acc = [SELECT Name FROM Account WHERE Id = :accountId LIMIT 1];

            // --- Appel MuleSoft : enrichissement externe ---
            String externalContext = callMuleSoftEnrichment(acc.Name);

            // --- Contexte CRM interne (opps + cases) ---
            String crmContext = buildCrmContext(accountId);

            // --- Input account ---
            ConnectApi.WrappedValue accountValue = new ConnectApi.WrappedValue();
            accountValue.value = new Map<String, String>{ 'id' => accountId };

            // --- Input context : CRM + données externes ---
            ConnectApi.WrappedValue contextValue = new ConnectApi.WrappedValue();
            contextValue.value = crmContext + '\n\n' + externalContext;

            Map<String, ConnectApi.WrappedValue> inputParams =
                new Map<String, ConnectApi.WrappedValue>();
            inputParams.put('Input:account', accountValue);
            inputParams.put('Input:context', contextValue);

            ConnectApi.EinsteinPromptTemplateGenerationsInput genInput =
                new ConnectApi.EinsteinPromptTemplateGenerationsInput();
            genInput.additionalConfig = new ConnectApi.EinsteinLlmAdditionalConfigInput();
            genInput.additionalConfig.applicationName = 'PromptBuilderPreview';
            genInput.additionalConfig.numGenerations = 1;
            genInput.isPreview = false;
            genInput.inputParams = inputParams;

            return invoker.invoke(TEMPLATE_API_NAME, genInput);

        } catch (Exception e) {
            throw new AuraHandledException('Échec IA : ' + e.getMessage());
        }
    }

    private static String callMuleSoftEnrichment(String accountName) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(MULESOFT_ENDPOINT);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody('{"accountName": "' + String.escapeSingleQuotes(accountName) + '"}');
            req.setTimeout(10000);

            HttpResponse res = new Http().send(req);

            if (res.getStatusCode() != 200) {
                return 'DONNÉES EXTERNES : indisponibles.\n';
            }

            Map<String, Object> data = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            Map<String, Object> legal = (Map<String, Object>) data.get('legal');
            Map<String, Object> news  = (Map<String, Object>) data.get('news');

            String ctx = 'DONNÉES LÉGALES (registre officiel) :\n';
            ctx += '- SIREN : '       + legal.get('siren')           + '\n';
            ctx += '- Dénomination : ' + legal.get('denomination')    + '\n';
            ctx += '- Statut : '       + (legal.get('statut') == 'A' ? 'Actif' : 'Inactif/Cessé') + '\n';
            ctx += '- Effectif INSEE : ' + legal.get('trancheEffectif') + '\n';
            ctx += '- Code NAF : '     + legal.get('codeNAF')         + '\n';
            ctx += '- Adresse : '      + legal.get('adresse')         + '\n';

            List<Object> dirigeants = (List<Object>) legal.get('dirigeants');
            if (dirigeants != null && !dirigeants.isEmpty()) {
                ctx += '- Dirigeants : ';
                List<String> dirs = new List<String>();
                for (Object d : dirigeants) {
                    Map<String, Object> dir = (Map<String, Object>) d;
                    dirs.add(dir.get('prenom') + ' ' + dir.get('nom') + ' (' + dir.get('role') + ')');
                }
                ctx += String.join(dirs, ' | ') + '\n';
            }

            ctx += '\nACTUALITÉS RÉCENTES (' + news.get('totalArticles') + ' résultats) :\n';
            List<Object> articles = (List<Object>) news.get('articles');
            if (articles != null) {
                for (Object a : articles) {
                    Map<String, Object> art = (Map<String, Object>) a;
                    ctx += '- [' + art.get('date') + '] ' + art.get('titre')
                        + ' (' + art.get('source') + ')\n';
                }
            }

            return ctx;

        } catch (Exception e) {
            return 'DONNÉES EXTERNES : erreur de récupération (' + e.getMessage() + ').\n';
        }
    }

    private static String buildCrmContext(String accountId) {
        List<Opportunity> opps = [
            SELECT Name, StageName, Amount, CloseDate
            FROM Opportunity
            WHERE AccountId = :accountId AND IsClosed = false
            ORDER BY CloseDate ASC LIMIT 10
        ];
        List<Case> cases = [
            SELECT CaseNumber, Subject, Status, Priority
            FROM Case
            WHERE AccountId = :accountId AND IsClosed = false
            ORDER BY CreatedDate DESC LIMIT 10
        ];

        String ctx = '';
        if (!opps.isEmpty()) {
            ctx += 'OPPORTUNITÉS OUVERTES (' + opps.size() + ') :\n';
            for (Opportunity o : opps) {
                ctx += '- ' + o.Name + ' | ' + o.StageName
                    + ' | ' + (o.Amount != null ? o.Amount + ' €' : 'N/A')
                    + ' | Clôture : ' + o.CloseDate + '\n';
            }
        } else {
            ctx += 'OPPORTUNITÉS OUVERTES : aucune.\n';
        }
        ctx += '\n';
        if (!cases.isEmpty()) {
            ctx += 'CASES OUVERTS (' + cases.size() + ') :\n';
            for (Case c : cases) {
                ctx += '- #' + c.CaseNumber + ' | ' + c.Subject
                    + ' | ' + c.Status + ' | ' + c.Priority + '\n';
            }
        } else {
            ctx += 'CASES OUVERTS : aucun.\n';
        }
        return ctx;
    }

    public class Account360Exception extends Exception {}
}