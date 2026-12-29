import { createGateways } from "./gateway.mjs";

const host = process.env.TAILNET_DEMO_HOST;
if (!host) throw new Error("TAILNET_DEMO_HOST is not set");

const { app, mail } = createGateways({
  local: {
    app: "http://127.0.0.1:5173",
    api: "http://127.0.0.1:54321",
    mail: "http://127.0.0.1:54324",
  },
  shared: { app: `https://${host}`, mail: `https://${host}:8444` },
});

app.listen(7710, "127.0.0.1");
mail.listen(7711, "127.0.0.1");
console.log(`serving https://${host} and https://${host}:8444`);
