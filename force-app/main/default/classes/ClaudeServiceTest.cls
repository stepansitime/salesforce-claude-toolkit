@IsTest
private class ClaudeServiceTest {

    /** Returns a fixed response so tests never call the real API. */
    private class ClaudeMock implements HttpCalloutMock {
        private Integer statusCode;
        private String body;
        public HttpRequest lastRequest;

        ClaudeMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }

        public HttpResponse respond(HttpRequest request) {
            lastRequest = request;
            HttpResponse response = new HttpResponse();
            response.setStatusCode(statusCode);
            response.setHeader('Content-Type', 'application/json');
            response.setBody(body);
            return response;
        }
    }

    private static final String OK_BODY =
        '{"id":"msg_1","type":"message","role":"assistant",' +
        '"content":[{"type":"text","text":"Hello from Claude"}],' +
        '"stop_reason":"end_turn"}';

    @IsTest
    static void ask_returnsTextAndSendsCorrectRequest() {
        ClaudeMock mock = new ClaudeMock(200, OK_BODY);
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        String answer = ClaudeService.ask('Be brief.', 'Say hello');
        Test.stopTest();

        Assert.areEqual('Hello from Claude', answer);
        Assert.areEqual('POST', mock.lastRequest.getMethod());
        Assert.areEqual('callout:Anthropic/v1/messages', mock.lastRequest.getEndpoint());
        Assert.areEqual('2023-06-01', mock.lastRequest.getHeader('anthropic-version'));

        Map<String, Object> sent = (Map<String, Object>) JSON.deserializeUntyped(mock.lastRequest.getBody());
        Assert.areEqual(ClaudeService.DEFAULT_MODEL, sent.get('model'));
        Assert.areEqual('Be brief.', sent.get('system'));
    }

    @IsTest
    static void ask_omitsBlankSystemPrompt() {
        ClaudeMock mock = new ClaudeMock(200, OK_BODY);
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        ClaudeService.ask(null, 'Say hello');
        Test.stopTest();

        Map<String, Object> sent = (Map<String, Object>) JSON.deserializeUntyped(mock.lastRequest.getBody());
        Assert.isFalse(sent.containsKey('system'), 'Blank system prompt should not be sent');
    }

    @IsTest
    static void ask_throwsOnApiError() {
        Test.setMock(HttpCalloutMock.class, new ClaudeMock(401, '{"type":"error"}'));

        Test.startTest();
        try {
            ClaudeService.ask(null, 'Say hello');
            Assert.fail('Expected a ClaudeException');
        } catch (ClaudeService.ClaudeException e) {
            Assert.isTrue(e.getMessage().contains('401'));
        }
        Test.stopTest();
    }

    @IsTest
    static void ask_throwsOnEmptyPrompt() {
        try {
            ClaudeService.ask(null, '  ');
            Assert.fail('Expected a ClaudeException');
        } catch (ClaudeService.ClaudeException e) {
            Assert.areEqual('The prompt is empty.', e.getMessage());
        }
    }

    @IsTest
    static void extractText_joinsTextBlocksAndSkipsOthers() {
        String body =
            '{"content":[' +
            '{"type":"text","text":"Part one"},' +
            '{"type":"tool_use","id":"t1","name":"x","input":{}},' +
            '{"type":"text","text":"Part two"}]}';

        Assert.areEqual('Part one\nPart two', ClaudeService.extractText(body));
    }

    @IsTest
    static void extractText_throwsWhenContentMissing() {
        try {
            ClaudeService.extractText('{"content":[]}');
            Assert.fail('Expected a ClaudeException');
        } catch (ClaudeService.ClaudeException e) {
            Assert.areEqual('The response has no content.', e.getMessage());
        }
    }
}
