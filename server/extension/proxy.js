// GET /api/v1/plugin/extension/custom-data-type-tnadiscovery/proxy?url=<encoded url>
// The Discovery API sends no CORS headers, so the frontend requests it through this endpoint.

const ALLOWED_HOST = 'discovery.nationalarchives.gov.uk';

let info = {};
if (process.argv.length >= 3) {
    info = JSON.parse(process.argv[2]);
}

// throws api-error to frontend
function throwError(error, description) {
    console.log(JSON.stringify({
        "error": {
            "code": "error.validation",
            "statuscode": 400,
            "realm": "api",
            "error": error,
            "parameters": {},
            "description": description
        }
    }));
    process.exit(0);
}

(async () => {
    let url;
    try {
        url = new URL(info.request?.query?.url?.[0]);
    } catch (e) {
        throwError('Invalid or missing url parameter', '');
    }

    // only forward to the Discovery API, never act as an open proxy
    if (url.protocol !== 'https:' || url.hostname !== ALLOWED_HOST) {
        throwError('URL not allowed', url.href);
    }

    try {
        const response = await fetch(url);
        if (!response.ok) {
            throwError('Request to Discovery API failed', response.status + ' ' + response.statusText);
        }
        process.stdout.write(await response.text());
    } catch (e) {
        throwError('Request to Discovery API failed', e.message);
    }
})();
