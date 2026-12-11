/**
 * CaseSummaryAction
 *
 * Invocable action that summarizes a Case with Claude.
 * Available in Flow Builder and as an Agentforce custom action.
 *
 * Input:  Case Id
 * Output: a short summary (status, customer problem, what was tried, next step)
 */
public with sharing class CaseSummaryAction {

    @TestVisible
    private static final String SYSTEM_PROMPT =
        'You are a Salesforce support assistant. Summarize the case for an agent who has ' +
        'not seen it before. Use at most 5 short bullet points: the customer problem, ' +
        'what has been tried, the current status, and the recommended next step. ' +
        'Do not invent facts that are not in the case.';

    public class Request {
        @InvocableVariable(required=true label='Case Id')
        public Id caseId;
    }

    public class Result {
        @InvocableVariable(label='Summary')
        public String summary;

        @InvocableVariable(label='Error message')
        public String errorMessage;
    }

    @InvocableMethod(
        label='Summarize Case with Claude'
        description='Returns a short AI summary of a Case, its description and recent comments.'
        category='AI'
        callout=true
    )
    public static List<Result> summarize(List<Request> requests) {
        Set<Id> caseIds = new Set<Id>();
        for (Request req : requests) {
            caseIds.add(req.caseId);
        }

        Map<Id, Case> casesById = new Map<Id, Case>([
            SELECT Id, CaseNumber, Subject, Description, Status, Priority, Origin,
                (SELECT CommentBody, CreatedDate
                   FROM CaseComments
                  ORDER BY CreatedDate DESC
                  LIMIT 20)
              FROM Case
             WHERE Id IN :caseIds
              WITH USER_MODE
        ]);

        List<Result> results = new List<Result>();
        for (Request req : requests) {
            Result result = new Result();
            Case record = casesById.get(req.caseId);
            if (record == null) {
                result.errorMessage = 'Case not found or not accessible: ' + req.caseId;
            } else {
                try {
                    result.summary = ClaudeService.ask(SYSTEM_PROMPT, buildPrompt(record));
                } catch (Exception e) {
                    result.errorMessage = e.getMessage();
                }
            }
            results.add(result);
        }
        return results;
    }

    /**
     * Turns a Case and its comments into plain text for the prompt.
     */
    @TestVisible
    private static String buildPrompt(Case record) {
        List<String> lines = new List<String>{
            'Case number: ' + record.CaseNumber,
            'Subject: ' + valueOrDash(record.Subject),
            'Status: ' + valueOrDash(record.Status),
            'Priority: ' + valueOrDash(record.Priority),
            'Origin: ' + valueOrDash(record.Origin),
            '',
            'Description:',
            valueOrDash(record.Description)
        };

        if (record.CaseComments != null && !record.CaseComments.isEmpty()) {
            lines.add('');
            lines.add('Recent comments (newest first):');
            for (CaseComment comment : record.CaseComments) {
                lines.add('- ' + comment.CreatedDate.format('yyyy-MM-dd HH:mm') + ': ' + comment.CommentBody);
            }
        }
        return String.join(lines, '\n');
    }

    private static String valueOrDash(String value) {
        return String.isBlank(value) ? '-' : value;
    }
}
