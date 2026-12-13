FROM python:3.11-alpine

RUN apk add --no-cache postgresql-client

WORKDIR /app
COPY runner/runner.py /app/runner.py

CMD ["python3", "/app/runner.py"]
