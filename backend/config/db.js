import mysql from 'mysql2/promise';
import dotenv from 'dotenv';
dotenv.config();

// MySQL 8 autentica con caching_sha2_password: sin TLS, el cliente necesita
// pedirle al servidor su clave pública. mysql2 lo bloquea por defecto porque
// en la red alguien podría cambiar esa clave. Si la base está en la misma
// máquina (loopback) la conexión no pasa por ninguna red, así que se permite.
const esLocal = ['localhost', '127.0.0.1', '::1'].includes(process.env.DB_HOST);

const pool = mysql.createPool({
  host: process.env.DB_HOST,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  port: process.env.DB_PORT || 3306,
  allowPublicKeyRetrieval: esLocal,
});

export default pool;
