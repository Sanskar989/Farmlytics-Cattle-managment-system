const express = require('express');
const os = require('os');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());

// Health check
app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    hostname: os.hostname()
  });
});

// Root
app.get('/', (req, res) => {
  res.json({
    message: 'Farmlytics API Server',
    version: '1.0.0',
    hostname: os.hostname()
  });
});

// API info
app.get('/api', (req, res) => {
  res.json({
    name: 'Farmlytics API',
    version: '1.0.0',
    endpoints: ['/health', '/api', '/api/status', '/api/services']
  });
});

// Status
app.get('/api/status', (req, res) => {
  res.json({
    status: 'running',
    environment: process.env.NODE_ENV || 'development',
    uptime: process.uptime(),
    memory: process.memoryUsage(),
    hostname: os.hostname()
  });
});

// Services
app.get('/api/services', (req, res) => {
  res.json({
    services: [
      { name: 'mqtt-broker', status: 'active', port: 1883 },
      { name: 'farmlytics-api', status: 'active', port: PORT }
    ]
  });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Farmlytics API running on port ${PORT}`);
});
