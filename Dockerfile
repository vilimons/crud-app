FROM python:3.12

# Define diretório de trabalho
WORKDIR /app

# Copia dependências primeiro (melhor para cache)
COPY requirements.txt .

# Instala dependências
RUN pip install --no-cache-dir -r requirements.txt

# Copia o restante do projeto
COPY . .

# Garante que a pasta src está no caminho do Python
ENV PYTHONPATH=/app/src

# Expõe a porta do app
EXPOSE 8501

# Comando para iniciar o servidor
CMD ["uvicorn", "src.main:app", "--host", "0.0.0.0", "--port", "8501"]
