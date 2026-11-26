#!/usr/bin/env node
// Stdio MCP server over the Spend Trends loopback agent API (the macOS app
// must be open). Same contract as scripts/agent_api: the port comes from the
// file the app writes in Application Support, not .env's AGENT_API_PORT, and
// requests wait out a hot restart.
//
// No npm dependencies: MCP over stdio is newline-delimited JSON-RPC 2.0.
import { readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createInterface } from 'node:readline';

const appRoot = join(dirname(fileURLToPath(import.meta.url)), '..');
const portFilePath = join(
  homedir(),
  'Library/Application Support/com.ethan.spend_trends/agent_api_port',
);
const defaultPort = 8791;
const restartWaitSeconds = 30;
const requestTimeoutMs = 120_000;

function readAppEnv() {
  const appEnv = {};
  for (const line of readFileSync(join(appRoot, '.env'), 'utf8').split('\n')) {
    const match = line.match(/^([A-Z0-9_]+)=(.*)$/);
    if (match) appEnv[match[1]] = match[2].trim();
  }
  return appEnv;
}

// Re-read on every attempt: after a hot restart the app may serve on a new
// free port and rewrite the file.
function agentApiPort() {
  try {
    const portText = readFileSync(portFilePath, 'utf8').trim();
    if (portText) return Number(portText);
  } catch {}
  return Number(readAppEnv().AGENT_API_PORT ?? defaultPort);
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/// Resolves the base URL of a run that answers /health, polling for up to
/// [restartWaitSeconds] (a hot restart leaves the port dead for a few seconds,
/// and the previous run's socket can hang rather than refuse).
async function liveBaseUrl() {
  let lastError;
  for (let attempt = 0; attempt < restartWaitSeconds; attempt++) {
    const baseUrl = `http://127.0.0.1:${agentApiPort()}`;
    try {
      const health = await fetch(`${baseUrl}/health`, {
        signal: AbortSignal.timeout(2000),
      });
      if (health.ok) return baseUrl;
      lastError = new Error(`/health returned ${health.status}`);
    } catch (error) {
      lastError = error;
    }
    await sleep(1000);
  }
  throw new Error(
    `Spend Trends agent API not reachable after ${restartWaitSeconds}s ` +
      `(is the macOS app open?): ${lastError?.message ?? lastError}`,
  );
}

async function callAgentApi(method, pathAndQuery, body) {
  const token = readAppEnv().AGENT_API_TOKEN;
  if (!token) throw new Error(`AGENT_API_TOKEN missing from ${appRoot}/.env`);
  const baseUrl = await liveBaseUrl();
  const response = await fetch(`${baseUrl}${pathAndQuery}`, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: body === undefined || body === null ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(requestTimeoutMs),
  });
  const responseText = await response.text();
  return { status: response.status, ok: response.ok, responseText };
}

function withQuery(path, queryParameters) {
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(queryParameters ?? {})) {
    if (value === undefined || value === null || value === '') continue;
    search.set(key, Array.isArray(value) ? value.join(',') : String(value));
  }
  const searchText = search.toString();
  return searchText ? `${path}?${searchText}` : path;
}

const transactionFilterProperties = {
  ids: { type: 'string', description: 'Comma-separated transaction ids' },
  category: {
    type: 'string',
    description: 'Comma-separated category ids; "none" for uncategorized',
  },
  area: {
    type: 'string',
    description:
      'Comma-separated conscious spending areas; "none" for spending whose category has none',
  },
  source: { type: 'string', enum: ['rule', 'unruled', 'none'] },
  account: { type: 'string', description: 'Comma-separated account ids' },
  accountKind: { type: 'string', description: 'Comma-separated account kinds' },
  rule: { type: 'string', description: 'Rule id' },
  search: {
    type: 'string',
    description: 'Case-insensitive substring of description or merchant',
  },
  note: { type: 'string', description: 'Case-insensitive substring of note' },
  hasNote: { type: 'boolean' },
  excludedFromLifestyleCosts: { type: 'boolean' },
  since: { type: 'string', description: 'yyyy-mm-dd, inclusive' },
  until: { type: 'string', description: 'yyyy-mm-dd, inclusive' },
  importedSince: {
    type: 'string',
    description: 'Rows first written at or after this instant, e.g. 2026-11-01T11:15',
  },
  minAmountCents: { type: 'integer', description: 'Compares magnitude' },
  maxAmountCents: { type: 'integer', description: 'Compares magnitude' },
  direction: { type: 'string' },
  includeExcluded: { type: 'boolean' },
  limit: { type: 'integer', description: 'Default 200' },
};

const ruleObjectSchema = {
  type: 'object',
  properties: {
    pattern: {
      type: 'string',
      description: 'Merchant text; omitted when matchType is account',
    },
    categoryId: { type: 'string' },
    matchType: { type: 'string', enum: ['contains', 'exact', 'account'] },
    accountId: { type: 'string' },
    note: { type: 'string' },
    excludesFromLifestyleCosts: { type: 'boolean' },
  },
  required: ['categoryId'],
};

const ruleChangesSchema = {
  type: 'object',
  properties: {
    rules: { type: 'array', items: ruleObjectSchema },
    deleteRuleIds: { type: 'array', items: { type: 'string' } },
  },
};

const tools = [
  {
    name: 'get_context',
    description:
      'GET /context: the categorization guide (read first), conscious spending areas, counts, categories, and rules.',
    inputSchema: { type: 'object', properties: {} },
    toRequest: () => ['GET', '/context'],
  },
  {
    name: 'get_projections',
    description:
      'GET /projections: the Projections tab retirement projection (earliest retirement / FIRE age, savings target, assumptions, Roth conversion comparison, every year in today\'s dollars).',
    inputSchema: { type: 'object', properties: {} },
    toRequest: () => ['GET', '/projections'],
  },
  {
    name: 'patch_projection_assumptions',
    description:
      'PATCH /projections/assumptions: change projection assumptions. Pass only the fields to change, using the keys from get_projections\' "assumptions" (e.g. {"retirementAge": 50}).',
    inputSchema: {
      type: 'object',
      properties: {
        assumptions: {
          type: 'object',
          description: 'Partial assumptions object',
          additionalProperties: true,
        },
      },
      required: ['assumptions'],
    },
    toRequest: ({ assumptions }) => ['PATCH', '/projections/assumptions', assumptions],
  },
  {
    name: 'get_transactions',
    description: 'GET /transactions filtered by the shared transaction query.',
    inputSchema: { type: 'object', properties: transactionFilterProperties },
    toRequest: (filters) => ['GET', withQuery('/transactions', filters)],
  },
  {
    name: 'get_transaction_totals',
    description: 'GET /transactions/totals for the shared transaction query.',
    inputSchema: { type: 'object', properties: transactionFilterProperties },
    toRequest: (filters) => ['GET', withQuery('/transactions/totals', filters)],
  },
  {
    name: 'plan_rules',
    description:
      'POST /rules/plan: dry run of rule upserts/deletions. Reports each rule, how many transactions it takes, and every category move (from -> to, with samples). Nothing is written.',
    inputSchema: ruleChangesSchema,
    toRequest: (ruleChanges) => ['POST', '/rules/plan', ruleChanges],
  },
  {
    name: 'apply_rules',
    description:
      'POST /rules: apply rule upserts/deletions (writes to PowerSync, syncs to other devices). Same body and report as plan_rules; run plan_rules first.',
    inputSchema: ruleChangesSchema,
    toRequest: (ruleChanges) => ['POST', '/rules', ruleChanges],
  },
  {
    name: 'request',
    description:
      'Any agent API route, for the long tail (e.g. GET /categories, GET /accounts, GET /merchants, GET /cash-flow, GET /duplicates, PATCH /transactions/<id> {"note"}, POST /categories, GET /life-events, GET /owned-assets, POST /banks/pull). Path includes any query string.',
    inputSchema: {
      type: 'object',
      properties: {
        method: { type: 'string', enum: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'] },
        path: { type: 'string', description: 'Starts with /, e.g. /rules?limit=20' },
        body: { type: 'object', additionalProperties: true },
      },
      required: ['method', 'path'],
    },
    toRequest: ({ method, path, body }) => {
      if (!path?.startsWith('/')) throw new Error('path must start with /');
      return [method, path, body];
    },
  },
];

const toolsByName = new Map(tools.map((tool) => [tool.name, tool]));

async function callTool(toolName, toolArguments) {
  const tool = toolsByName.get(toolName);
  if (!tool) throw new Error(`Unknown tool ${toolName}`);
  const [method, pathAndQuery, body] = tool.toRequest(toolArguments ?? {});
  try {
    const agentResponse = await callAgentApi(method, pathAndQuery, body);
    const statusLine = agentResponse.ok ? '' : `HTTP ${agentResponse.status}\n`;
    return {
      content: [{ type: 'text', text: statusLine + agentResponse.responseText }],
      isError: !agentResponse.ok,
    };
  } catch (error) {
    return { content: [{ type: 'text', text: String(error?.message ?? error) }], isError: true };
  }
}

function send(message) {
  process.stdout.write(JSON.stringify(message) + '\n');
}

async function handleRpc(rpc) {
  switch (rpc.method) {
    case 'initialize':
      return {
        protocolVersion: rpc.params?.protocolVersion ?? '2025-06-18',
        capabilities: { tools: {} },
        serverInfo: { name: 'spend-trends', version: '1.0.0' },
        instructions:
          'Typed access to the running Spend Trends macOS app (finances: FIRE age, projections, categories, rules). Call get_context before categorizing.',
      };
    case 'ping':
      return {};
    case 'tools/list':
      return {
        tools: tools.map(({ name, description, inputSchema }) => ({
          name,
          description,
          inputSchema,
        })),
      };
    case 'tools/call':
      return callTool(rpc.params?.name, rpc.params?.arguments);
    default: {
      const unknownMethod = new Error(`Method not found: ${rpc.method}`);
      unknownMethod.code = -32601;
      throw unknownMethod;
    }
  }
}

createInterface({ input: process.stdin }).on('line', async (line) => {
  if (!line.trim()) return;
  let rpc;
  try {
    rpc = JSON.parse(line);
  } catch {
    send({ jsonrpc: '2.0', id: null, error: { code: -32700, message: 'Parse error' } });
    return;
  }
  // Notifications (no id) need no reply.
  if (rpc.id === undefined || rpc.id === null) return;
  try {
    send({ jsonrpc: '2.0', id: rpc.id, result: await handleRpc(rpc) });
  } catch (error) {
    send({
      jsonrpc: '2.0',
      id: rpc.id,
      error: { code: error.code ?? -32603, message: String(error?.message ?? error) },
    });
  }
});
