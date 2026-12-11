@IsTest
private class CaseSummaryActionTest {

    private class ClaudeMock implements HttpCalloutMock {
        private Integer statusCode;
        private String body;
        public String lastBody;

        ClaudeMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }

        public HttpResponse respond(HttpRequest request) {
            lastBody = request.getBody();
            HttpResponse response = new HttpResponse();
            response.setStatusCode(statusCode);
            response.setBody(body);
            return response;
        }
    }

    @TestSetup
    static void createData() {
        Case record = new Case(
            Subject = 'Cannot log in to the portal',
            Description = 'Customer gets an error after resetting the password.',
            Status = 'New',
            Priority = 'High',
            Origin = 'Email'
        );
        insert record;
        insert new CaseComment(ParentId = record.Id, CommentBody = 'Asked customer to clear the browser cache.');
    }

    private static CaseSummaryAction.Request requestFor(Id caseId) {
        CaseSummaryAction.Request req = new CaseSummaryAction.Request();
        req.caseId = caseId;
        return req;
    }

    @IsTest
    static void summarize_returnsSummaryAndSendsCaseData() {
        Case record = [SELECT Id FROM Case LIMIT 1];
        ClaudeMock mock = new ClaudeMock(200,
            '{"content":[{"type":"text","text":"- Login error after password reset"}]}');
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        List<CaseSummaryAction.Result> results =
            CaseSummaryAction.summarize(new List<CaseSummaryAction.Request>{ requestFor(record.Id) });
        Test.stopTest();

        Assert.areEqual(1, results.size());
        Assert.areEqual('- Login error after password reset', results[0].summary);
        Assert.isNull(results[0].errorMessage);
        Assert.isTrue(mock.lastBody.contains('Cannot log in to the portal'), 'Subject should be in the prompt');
        Assert.isTrue(mock.lastBody.contains('clear the browser cache'), 'Comments should be in the prompt');
    }

    @IsTest
    static void summarize_returnsErrorMessageOnApiFailure() {
        Case record = [SELECT Id FROM Case LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new ClaudeMock(500, '{"type":"error"}'));

        Test.startTest();
        List<CaseSummaryAction.Result> results =
            CaseSummaryAction.summarize(new List<CaseSummaryAction.Request>{ requestFor(record.Id) });
        Test.stopTest();

        Assert.isNull(results[0].summary);
        Assert.isTrue(results[0].errorMessage.contains('500'));
    }

    @IsTest
    static void summarize_handlesMissingCase() {
        Case record = [SELECT Id FROM Case LIMIT 1];
        Id missingId = record.Id;
        delete record;

        Test.startTest();
        List<CaseSummaryAction.Result> results =
            CaseSummaryAction.summarize(new List<CaseSummaryAction.Request>{ requestFor(missingId) });
        Test.stopTest();

        Assert.isNull(results[0].summary);
        Assert.isTrue(results[0].errorMessage.startsWith('Case not found'));
    }
}
