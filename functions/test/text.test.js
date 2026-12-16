const test = require("node:test");
const assert = require("node:assert/strict");
const { cleanText } = require("../text");

test("cleanText keeps Turkish letters, drops BOM and control characters", () => {
  assert.equal(cleanText("﻿Şampiyon Galatasaray, ığdır İzmir çöğüş\u0000"), "Şampiyon Galatasaray, ığdır İzmir çöğüş");
  assert.equal(cleanText("satır\nsekme\t"), "satır\nsekme\t");
  assert.equal(cleanText(null), "");
  assert.equal(cleanText(42), "42");
});
