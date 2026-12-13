FROM python:3.11-alpine

RUN apk add --no-cache postgresql-client bash

WORKDIR /app

COPY . /app

RUN sed -i 's/\r$//' /app/runner/runner.sh && chmod +x /app/runner/runner.sh

CMD ["/bin/bash", "/app/runner/runner.sh"]
