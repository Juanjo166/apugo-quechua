'use strict';

const { SecretsManagerClient, GetSecretValueCommand } = require('@aws-sdk/client-secrets-manager');
const { createHandler } = require('./adapter');
const chatbot = require('./chatbot');

const secrets = new SecretsManagerClient({});

/** Lee la clave una vez por instancia. Sin ella, chatbot.js responde config_error. */
async function loadGroqKey() {
  if (process.env.GROQ_API_KEY) return;
  try {
    const secret = await secrets.send(
      new GetSecretValueCommand({ SecretId: process.env.GROQ_SECRET_ARN }));
    process.env.GROQ_API_KEY = (secret.SecretString || '').trim();
  } catch (err) {
    console.error('No se pudo leer la clave del tutor:', err.name);
  }
}

exports.handler = createHandler(chatbot, loadGroqKey);
