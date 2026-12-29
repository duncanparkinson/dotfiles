import assert from "node:assert/strict";
import { test } from "node:test";
import { createTranslator, isApiPath } from "./translate.mjs";

const { toLocal, toShared } = createTranslator({
  local: {
    app: "http://127.0.0.1:5173",
    api: "http://127.0.0.1:54321",
    mail: "http://127.0.0.1:54324",
  },
  shared: { app: "https://demo.example", mail: "https://demo.example:8444" },
});

const cases = [
  ["the app", "http://127.0.0.1:5173/home", "https://demo.example/home"],
  ["the API", "http://127.0.0.1:54321/auth/v1/verify", "https://demo.example/auth/v1/verify"],
  ["the mail viewer", "http://127.0.0.1:54324/view/1", "https://demo.example:8444/view/1"],
  ["an encoded address", "to=http%3A%2F%2F127.0.0.1%3A5173%2Fapp", "to=https%3A%2F%2Fdemo.example%2Fapp"],
  [
    "an encoded API address",
    "to=http%3A%2F%2F127.0.0.1%3A54321%2Fauth%2Fv1",
    "to=https%3A%2F%2Fdemo.example%2Fauth%2Fv1",
  ],
  ["an escaped address in JSON", '"http:\\/\\/127.0.0.1:5173\\/app"', '"https:\\/\\/demo.example\\/app"'],
  [
    "several addresses at once",
    "http://127.0.0.1:54321/auth/v1/verify?redirect_to=http://127.0.0.1:5173/a http://127.0.0.1:5173/b",
    "https://demo.example/auth/v1/verify?redirect_to=https://demo.example/a https://demo.example/b",
  ],
];

for (const [name, local, shared] of cases) {
  test(`translates ${name} both ways`, () => {
    assert.equal(toShared(local), shared);
    assert.equal(toLocal(shared), local);
  });
}

test("shares local addresses written as localhost", () => {
  assert.equal(toShared("http://localhost:5173/home"), "https://demo.example/home");
  assert.equal(toShared("http://localhost:54321/rest/v1"), "https://demo.example/rest/v1");
  assert.equal(toShared("http://localhost:54324/view/1"), "https://demo.example:8444/view/1");
  assert.equal(toShared("http://localhost:54322"), "http://localhost:54322");
});

test("leaves other ports on either host alone", () => {
  assert.equal(toShared("http://127.0.0.1:54322"), "http://127.0.0.1:54322");
  assert.equal(toLocal("https://demo.example:8443/hub"), "https://demo.example:8443/hub");
});

test("tells API requests from app pages", () => {
  assert.equal(isApiPath("/functions/v1/coursework-index?x=1"), true);
  assert.equal(isApiPath("/auth/v1"), true);
  assert.equal(isApiPath("/auth/v10"), false);
  assert.equal(isApiPath("/app/profile?next=/auth/v1/verify"), false);
});
