import { execFileSync } from "node:child_process";
import { createRequire } from "node:module";
import { homedir } from "node:os";

const [email] = process.argv.slice(2);
if (!email) throw new Error("usage: node login-link.mjs <email>");

const app = `${homedir()}/projects/monoco/app`;
for (const file of [".env.local", ".env"]) {
  try {
    process.loadEnvFile(`${app}/${file}`);
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
  }
}

const { Self } = JSON.parse(
  execFileSync("/Applications/Tailscale.app/Contents/MacOS/Tailscale", ["status", "--json"]),
);
const shared = `https://${Self.DNSName.replace(/\.$/, "")}`;

const { createClient } = createRequire(`${app}/package.json`)("@supabase/supabase-js");
const db = createClient("http://127.0.0.1:54321", process.env.VITE_SUPABASE_SERVICE_ROLE_KEY);
const { data, error } = await db.auth.admin.generateLink({ type: "magiclink", email });
if (error) throw error;

const link = new URL("/auth/v1/verify", shared);
link.search = new URLSearchParams({
  token: data.properties.hashed_token,
  type: "magiclink",
  redirect_to: shared,
});
console.log(link.href);
