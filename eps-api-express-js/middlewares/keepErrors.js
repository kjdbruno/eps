// The city's gateway, in front of https://eps-api.sanfernandocity.gov.ph, replaces every error answer with its own HTML page, so an
// app never learns what was wrong. A client that sends "X-Eps-Keep-Errors: 1" (the mobile app) gets a refusal (4xx) as a 200 with
// the real status in "X-Eps-Status" and the body as it was. That is only what goes over the wire: inside the server the status
// stays what it was, so the limits that count failed sign-ins see the truth. A server failure (5xx) is left as it is.
module.exports = (req, res, next) => {
    if (req.get('x-eps-keep-errors') !== '1') return next();

    const writeHead = res.writeHead;
    res.writeHead = function (status, ...rest) {
        if (status < 400 || status > 499) return writeHead.call(this, status, ...rest);
        this.setHeader('X-Eps-Status', String(status));
        this.setHeader('Access-Control-Expose-Headers', 'X-Eps-Status');
        writeHead.call(this, 200, ...rest);
        this.statusCode = status;
        return this;
    };
    next();
};
