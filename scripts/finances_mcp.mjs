#!/usr/bin/env node
// Stdio MCP server over the Finances loopback agent API (the macOS app must be
// open). Same contract as scripts/agent_api: the port comes from the file the
// app writes in Application Support, not .env's AGENT_API_PORT, and requests
// wait out a hot restart. The server itself is ethan_sync's shared proxy; this
// file declares the Finances tools.
import { homedir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { runAgentApiMcpServer } from '../../ethan_sync/scripts/agent_api_mcp.mjs';

function withQuery(path, queryParameters) {
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(queryParameters ?? {})) {
    if (value === undefined || value === null || value === '') continue;
    search.set(key, Array.isArray(value) ? value.join(',') : String(value));
  }
  const searchText = search.toString();
  return searchText ? `${path}?${searchText}` : path;
}

const object = (properties, required = []) => ({
  type: 'object', properties, required, additionalProperties: false,
});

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

const ruleChangesSchema = object({
  rules: { type: 'array', items: ruleObjectSchema },
  deleteRuleIds: { type: 'array', items: { type: 'string' } },
});

const tools = [
  {
    name: 'get_context',
    description:
      'GET /context: the categorization guide (read first), conscious spending areas, counts, categories, and rules.',
    inputSchema: object({}),
    annotations: { readOnlyHint: true, openWorldHint: false },
    toRequest: () => ['GET', '/context'],
  },
  {
    name: 'get_retirement',
    description:
      'GET /retirement: the Retirement tab retirement (earliest retirement / FIRE age, savings target, assumptions, Roth conversion comparison, every year in today\'s dollars).',
    inputSchema: object({}),
    annotations: { readOnlyHint: true, openWorldHint: false },
    toRequest: () => ['GET', '/retirement'],
  },
  {
    name: 'patch_retirement_assumptions',
    description:
      'PATCH /retirement/assumptions: change retirement assumptions. Pass only the fields to change, using the keys from get_retirement\' "assumptions" (e.g. {"retirementAge": 50}).',
    inputSchema: object({
      assumptions: {
        type: 'object',
        description: 'Partial assumptions object',
        additionalProperties: true,
      },
    }, ['assumptions']),
    annotations: { idempotentHint: true, openWorldHint: false },
    toRequest: ({ assumptions }) => ['PATCH', '/retirement/assumptions', assumptions],
  },
  {
    name: 'get_transactions',
    description: 'GET /transactions filtered by the shared transaction query.',
    inputSchema: object(transactionFilterProperties),
    annotations: { readOnlyHint: true, openWorldHint: false },
    toRequest: (filters) => ['GET', withQuery('/transactions', filters)],
  },
  {
    name: 'get_transaction_totals',
    description: 'GET /transactions/totals for the shared transaction query.',
    inputSchema: object(transactionFilterProperties),
    annotations: { readOnlyHint: true, openWorldHint: false },
    toRequest: (filters) => ['GET', withQuery('/transactions/totals', filters)],
  },
  {
    name: 'plan_rules',
    description:
      'POST /rules/plan: dry run of rule upserts/deletions. Reports each rule, how many transactions it takes, and every category move (from -> to, with samples). Nothing is written.',
    inputSchema: ruleChangesSchema,
    annotations: { readOnlyHint: true, openWorldHint: false },
    toRequest: (ruleChanges) => ['POST', '/rules/plan', ruleChanges],
  },
  {
    name: 'apply_rules',
    description:
      'POST /rules: apply rule upserts/deletions (writes to PowerSync, syncs to other devices). Same body and report as plan_rules; run plan_rules first.',
    inputSchema: ruleChangesSchema,
    annotations: { destructiveHint: true, openWorldHint: false },
    toRequest: (ruleChanges) => ['POST', '/rules', ruleChanges],
  },
  {
    name: 'request',
    description:
      'Any agent API route, for the long tail (e.g. GET /categories, GET /accounts, GET /merchants, GET /cash-flow, GET /duplicates, PATCH /transactions/<id> {"note"}, POST /categories, GET /life-events, GET /owned-assets, POST /banks/pull). Path includes any query string.',
    inputSchema: object({
      method: { type: 'string', enum: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'] },
      path: { type: 'string', description: 'Starts with /, e.g. /rules?limit=20' },
      body: { type: 'object', additionalProperties: true },
    }, ['method', 'path']),
    annotations: { destructiveHint: true },
    toRequest: ({ method, path, body }) => {
      if (!path?.startsWith('/')) throw new Error('path must start with /');
      return [method, path, body];
    },
  },
];

runAgentApiMcpServer({
  serverName: 'finances',
  version: '1.0.0',
  instructions:
    'Typed access to the running Finances macOS app (finances: FIRE age, retirement, categories, rules). Call get_context before categorizing.',
  appRoot: join(dirname(fileURLToPath(import.meta.url)), '..'),
  portFilePath: join(homedir(), 'Library/Application Support/com.ethan.spend_trends/agent_api_port'),
  defaultPort: 8791,
  tools,
});
