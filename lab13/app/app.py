from pathlib import Path
from socket import gethostname

from flask import Flask, render_template_string

app = Flask(__name__)


@app.get("/")
def index():
    image_id = Path("/etc/lab13-image-id").read_text().strip()
    return render_template_string(
        """<!doctype html>
<html lang="ru">
<meta charset="utf-8">
<title>Практическая работа №13</title>
<h1>Flask + Nginx</h1>
<p>Egor Nikonenko, БПМИ231С</p>
<p>VM: {{ hostname }}</p>
<p>Image: {{ image_id }}</p>
</html>""",
        hostname=gethostname(),
        image_id=image_id,
    )
