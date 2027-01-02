#!/usr/bin/env node
// Prints the access key for the Chrome extension in amazon_order_reader/, signed
// with Finances' own POWERSYNC_JWT_SECRET. What it may do is in
// db/postgrest-roles.sql. Sign a new one after that secret changes.
//
//   node scripts/sign_amazon_order_reader_key.mjs | pbcopy
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { signLastingToken } from '../../ethan_sync/scripts/sync_token.mjs';

const envFile = join(import.meta.dirname, '..', '.env');
const secret = readFileSync(envFile, 'utf8').match(/^POWERSYNC_JWT_SECRET=(.+)$/m)?.[1].trim();
if (!secret) throw new Error(`Set POWERSYNC_JWT_SECRET in ${envFile}.`);
process.stdout.write(signLastingToken({
  secret, appName: 'finances', role: 'finances_amazon_order_reader', heldBy: 'amazon_order_reader',
}));
