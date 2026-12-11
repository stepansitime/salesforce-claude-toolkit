/**
 * ClaudeService
 *
 * Minimal, production-minded wrapper around the Anthropic Messages API.
 * Authentication is handled by a Named Credential ("Anthropic"), so no API key
 * is ever stored in code, custom settings or custom metadata.
 *
 * Usage:
 *   String answer = ClaudeService.ask(
 *       'You are a concise Salesforce support assistant.',
 *       'Summarize this case: ...'
 *   );
 */
public with sharing class ClaudeService {

    public class ClaudeException extends Exception {}

    /** Named Credential that points to https://api.anthropic.com */
    @TestVisible
    private static final String NAMED_CREDENTIAL = 'callout:Anthropic';

    /** Check https://docs.claude.com for the current model names. */
    public static final String DEFAULT_MODEL = 'claude-sonnet-5-5';
    public static final Integer DEFAULT_MAX_TOKENS = 1024;

    private static final String ANTHROPIC_VERSION = '2023-06-01';
    private static final Integer TIMEOUT_MS = 120000;

    /**
     * Sends one prompt to Claude with the default model and token limit.
     * @param systemPrompt optional instructions that shape the answer (may be blank)
     * @param userPrompt   the question or content to process (required)
     * @return the text of Claude's answer
     */
    public static String ask(String systemPrompt, String userPrompt) {
        return ask(systemPrompt, userPrompt, DEFAULT_MODEL, DEFAULT_MAX_TOKENS);
    }

    /**
     * Sends one prompt to Claude.
     * @param systemPrompt optional instructions that shape the answer (may be blank)
     * @param userPrompt   the question or content to process (required)
     * @param model        model name, e.g. ClaudeService.DEFAULT_MODEL
     * @param maxTokens    upper limit for the length of the answer
     * @return the text of Claude's answer
     */
    public static String ask(String systemPrompt, String userPrompt, String model, Integer maxTokens) {
        if (String.isBlank(userPrompt)) {
            throw new ClaudeException('The prompt is empty.');
        }

        Map<String, Object> body = new Map<String, Object>{
            'model' => String.isBlank(model) ? DEFAULT_MODEL : model,
            'max_tokens' => (maxTokens == null || maxTokens <= 0) ? DEFAULT_MAX_TOKENS : maxTokens,
            'messages' => new List<Object>{
                new Map<String, Object>{ 'role' => 'user', 'content' => userPrompt }
            }
        };
        if (String.isNotBlank(systemPrompt)) {
            body.put('system', systemPrompt);
        }

        HttpRequest request = new HttpRequest();
        request.setEndpoint(NAMED_CREDENTIAL + '/v1/messages');
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');
        request.setHeader('anthropic-version', ANTHROPIC_VERSION);
        request.setTimeout(TIMEOUT_MS);
        request.setBody(JSON.serialize(body));

        HttpResponse response = new Http().send(request);

        if (response.getStatusCode() != 200) {
            throw new ClaudeException(
                'Claude API returned ' + response.getStatusCode() + ': ' + response.getBody().left(500)
            );
        }
        return extractText(response.getBody());
    }

    /**
     * Joins all text blocks of a Messages API response into one string.
     */
    @TestVisible
    private static String extractText(String responseBody) {
        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
        List<Object> content = (List<Object>) parsed.get('content');
        if (content == null || content.isEmpty()) {
            throw new ClaudeException('The response has no content.');
        }

        List<String> parts = new List<String>();
        for (Object block : content) {
            Map<String, Object> item = (Map<String, Object>) block;
            if ('text'.equals(item.get('type'))) {
                parts.add((String) item.get('text'));
            }
        }
        return String.join(parts, '\n').trim();
    }
}
