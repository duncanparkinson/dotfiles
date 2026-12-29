const API_PATHS = ["auth", "rest", "functions", "storage", "realtime", "graphql"].map(
  (service) => `/${service}/v1`,
);

const SPELLINGS = [
  (text) => text,
  (text) => encodeURIComponent(text),
  (text) => text.replaceAll("/", "\\/"),
];

const escapeRegExp = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

const NOT_ANOTHER_PORT = "(?!:\\d|%3A\\d|\\d)";

function swap(from, to) {
  return SPELLINGS.map((spell) => [
    new RegExp(escapeRegExp(spell(from)) + NOT_ANOTHER_PORT, "gi"),
    () => spell(to),
  ]);
}

const apply = (swaps) => (text) =>
  swaps.reduce((result, [pattern, replacement]) => result.replace(pattern, replacement), text);

export function isApiPath(url) {
  const { pathname } = new URL(url, "http://any");
  return API_PATHS.some((path) => pathname === path || pathname.startsWith(`${path}/`));
}

function swapLocal(from, to) {
  return [from, from.replace("127.0.0.1", "localhost")].flatMap((address) => swap(address, to));
}

export function createTranslator({ local, shared }) {
  return {
    toShared: apply([
      ...swapLocal(local.api, shared.app),
      ...swapLocal(local.app, shared.app),
      ...swapLocal(local.mail, shared.mail),
    ]),
    toLocal: apply([
      ...swap(shared.mail, local.mail),
      ...API_PATHS.flatMap((path) => swap(shared.app + path, local.api + path)),
      ...swap(shared.app, local.app),
    ]),
  };
}
