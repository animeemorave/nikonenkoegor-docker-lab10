FROM python:3.12-alpine

WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY app1.py ./

RUN adduser -S www
USER www

ENTRYPOINT ["python3"]
CMD ["app1.py"]
