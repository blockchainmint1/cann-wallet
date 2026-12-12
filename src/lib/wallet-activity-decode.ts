/**
 * Pure reading of public explorer transactions into wallet history rows.
 * Display only: balances come from separate network reads.
 */
export type MempoolTx = {
  txid: string;
  status?: { confirmed?: boolean; block_time?: number };
  vin?: { prevout?: { scriptpubkey_address?: string; value?: number } }[];
  vout?: { scriptpubkey_address?: string; scriptpubkey?: string; value?: number }[];
};

export type ActivityRow = {
  txid: string;
  time: number | null;
  confirmed: boolean;
  direction: "in" | "out";
  txc: number;
  /** The other party (sender for incoming, recipient for outgoing), best guess. */
  counterparty?: string | null;
  /** Omni token moved in this tx, sized to THIS address's share. */
  token?: { symbol: string; propertyId: number; amount: number } | null;
  /** The wallet address this row was read for. */
  account?: string;
};

export type OmniDecoded = {
  propertyId: number;
  amount: bigint;
  sender: string | null;
  /** Addresses Omni credits: one for a simple send, each recipient for Send-To-Many. */
  references: string[];
  /** Send-To-Many (type 7): exact amount per recipient. */
  allocations?: { address: string; amount: bigint }[];
};

export const TOKEN_SYMBOLS: Record<number, string> = { 39: "TSD", 37: "POP", 40: "phPOP" };

/**
 * The single address a Simple Send or type 55 credits: set aside one output
 * back to the sender (its change), then take the last remaining address
 * output. Other outputs, such as dust to another address, receive no tokens.
 */
export function omniReference(tx: MempoolTx, sender: string | null): string | null {
  const outputs = (tx.vout ?? [])
    .map((v) => v.scriptpubkey_address)
    .filter((a): a is string => !!a);
  const change = sender ? outputs.indexOf(sender) : -1;
  if (change >= 0) outputs.splice(change, 1);
  return outputs[outputs.length - 1] ?? null;
}

/**
 * Decode an Omni Class C payload from the OP_RETURN output. Handles Simple
 * Send (0), Send-To-Many (7, each recipient's own amount) and the TSD
 * distributor's type 55 (Simple Send layout + one trailing control byte).
 */
export function decodeOmni(tx: MempoolTx): OmniDecoded | null {
  let payload: string | null = null;
  for (const v of tx.vout ?? []) {
    const sc = (v.scriptpubkey ?? "").toLowerCase();
    if (!sc.startsWith("6a")) continue;
    const at = sc.indexOf("6f6d6e69");
    if (at >= 0) { payload = sc.slice(at + 8); break; }
  }
  if (!payload || payload.length < 16) return null;
  const type = parseInt(payload.slice(4, 8), 16);
  const sender = tx.vin?.[0]?.prevout?.scriptpubkey_address ?? null;
  try {
    if (type === 7) {
      const propertyId = parseInt(payload.slice(8, 16), 16);
      const count = parseInt(payload.slice(16, 18), 16);
      if (!(propertyId > 0) || !count) return null;
      const allocations: { address: string; amount: bigint }[] = [];
      let total = 0n;
      for (let i = 0; i < count; i++) {
        const chunk = payload.slice(18 + i * 18, 36 + i * 18);
        if (chunk.length < 18) return null;
        const address = tx.vout?.[parseInt(chunk.slice(0, 2), 16)]?.scriptpubkey_address;
        const amt = BigInt("0x" + chunk.slice(2));
        if (!address) continue;
        allocations.push({ address, amount: amt });
        total += amt;
      }
      return { propertyId, amount: total, sender, references: allocations.map((a) => a.address), allocations };
    }
    if ((type !== 0 && type !== 55) || payload.length < 32) return null;
    const propertyId = parseInt(payload.slice(8, 16), 16);
    const amount = BigInt("0x" + payload.slice(16, 32));
    if (!(propertyId > 0)) return null;
    const reference = omniReference(tx, sender);
    return { propertyId, amount, sender, references: reference ? [reference] : [] };
  } catch {
    return null;
  }
}

/** One history row for `addr`; a token amount only when Omni debits or credits `addr`. */
export function activityRow(
  tx: MempoolTx,
  addr: string,
  o: OmniDecoded | null,
  divisible: boolean,
): ActivityRow {
  const inSum = (tx.vin ?? [])
    .filter((v) => v.prevout?.scriptpubkey_address === addr)
    .reduce((a, v) => a + (v.prevout?.value ?? 0), 0);
  const outSum = (tx.vout ?? [])
    .filter((v) => v.scriptpubkey_address === addr)
    .reduce((a, v) => a + (v.value ?? 0), 0);
  const net = outSum - inSum;
  let token: ActivityRow["token"] = null;
  let dir: "in" | "out" = net >= 0 ? "in" : "out";
  if (o && (o.sender === addr || o.references.includes(addr))) {
    const incoming = o.sender !== addr;
    dir = incoming ? "in" : "out";
    // Incoming multi-send: only OUR share, never the batch total.
    const units = incoming && o.allocations
      ? o.allocations.reduce((sum, a) => (a.address === addr ? sum + a.amount : sum), 0n)
      : o.amount;
    token = {
      propertyId: o.propertyId,
      symbol: TOKEN_SYMBOLS[o.propertyId] ?? `#${o.propertyId}`,
      amount: Number(units) / (divisible ? 1e8 : 1),
    };
  }
  const counterparty =
    dir === "in"
      ? (o && o.sender !== addr ? o.sender : null) ??
        (tx.vin ?? []).map((v) => v.prevout?.scriptpubkey_address).find((a) => a && a !== addr) ??
        null
      : (o ? o.references.find((a) => a !== addr) : null) ??
        (tx.vout ?? []).map((v) => v.scriptpubkey_address).find((a) => a && a !== addr) ??
        null;
  return {
    token,
    counterparty,
    account: addr,
    txid: tx.txid,
    time: tx.status?.block_time ?? null,
    confirmed: Boolean(tx.status?.confirmed),
    direction: dir,
    txc: Math.abs(net) / 1e8,
  };
}
