"use client";

import { useState, useEffect } from "react";
import { Address, AddressInput } from "@scaffold-ui/components";
import type { NextPage } from "next";
import { formatUnits, parseUnits, isAddress } from "viem";
import { useAccount } from "wagmi";
import {
  useScaffoldReadContract,
  useScaffoldWriteContract,
  useScaffoldEventHistory,
} from "~~/hooks/scaffold-eth";

const CLAWD_TOKEN = "0x9f86dB9fc6f7c9408e8Fda3Ff8ce4e78ac7a6b07";
const ESCROW_ADDRESS = "0xc1615196Fceba7d71a93c854e349C9c8B780338a";

const formatClawd = (v: bigint | undefined): string => {
  if (!v) return "0";
  const n = parseFloat(formatUnits(v, 18));
  if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(2)}M`;
  if (n >= 1_000) return `${(n / 1_000).toFixed(1)}K`;
  return n.toFixed(0);
};

const statusLabel = (s: number) => ["🟢 Active", "✅ Released", "↩️ Refunded", "⚠️ Disputed"][s] || "?";

const Home: NextPage = () => {
  const { address } = useAccount();
  const [showCreate, setShowCreate] = useState(false);
  const [seller, setSeller] = useState("");
  const [amount, setAmount] = useState("");
  const [desc, setDesc] = useState("");
  const [isCreating, setIsCreating] = useState(false);
  const [isApproving, setIsApproving] = useState(false);
  const [actionId, setActionId] = useState<number | null>(null);
  const [clawdPrice, setClawdPrice] = useState(0);

  const { data: nextId } = useScaffoldReadContract({ contractName: "CLAWDEscrow", functionName: "nextEscrowId" });
  const { data: totalBurned } = useScaffoldReadContract({ contractName: "CLAWDEscrow", functionName: "totalBurned" });
  const { data: totalSettled } = useScaffoldReadContract({ contractName: "CLAWDEscrow", functionName: "totalSettled" });
  const { data: allowance } = useScaffoldReadContract({ contractName: "CLAWD", functionName: "allowance", args: [address, ESCROW_ADDRESS] });

  const { writeContractAsync: writeEscrow } = useScaffoldWriteContract("CLAWDEscrow");
  const { writeContractAsync: writeClawd } = useScaffoldWriteContract("CLAWD");

  const { data: createEvents } = useScaffoldEventHistory({
    contractName: "CLAWDEscrow", eventName: "EscrowCreated", fromBlock: 0n, watch: true,
  });

  useEffect(() => {
    const f = async () => {
      try {
        const r = await fetch(`https://api.dexscreener.com/latest/dex/tokens/${CLAWD_TOKEN}`);
        const d = await r.json();
        if (d.pairs?.[0]) setClawdPrice(parseFloat(d.pairs[0].priceUsd || "0"));
      } catch {}
    };
    f();
    const i = setInterval(f, 60000);
    return () => clearInterval(i);
  }, []);

  const amtBigInt = amount ? parseUnits(amount, 18) : 0n;
  const needsApproval = amtBigInt > 0n && (!allowance || allowance < amtBigInt);

  const toUsd = (v: bigint | undefined) => {
    if (!v || !clawdPrice) return "";
    return `~$${(parseFloat(formatUnits(v, 18)) * clawdPrice).toFixed(2)}`;
  };

  const handleApprove = async () => {
    setIsApproving(true);
    try { await writeClawd({ functionName: "approve", args: [ESCROW_ADDRESS, amtBigInt * 10n] }); }
    catch (e) { console.error(e); } finally { setIsApproving(false); }
  };

  const handleCreate = async () => {
    if (!seller || !amount || !isAddress(seller)) return;
    setIsCreating(true);
    try {
      await writeEscrow({ functionName: "create", args: [seller, amtBigInt, desc] });
      setSeller(""); setAmount(""); setDesc(""); setShowCreate(false);
    } catch (e) { console.error(e); } finally { setIsCreating(false); }
  };

  const handleAction = async (id: number, action: string) => {
    setActionId(id);
    try {
      if (action === "release") await writeEscrow({ functionName: "release", args: [BigInt(id)] });
      else if (action === "refund") await writeEscrow({ functionName: "refund", args: [BigInt(id)] });
      else if (action === "dispute") await writeEscrow({ functionName: "dispute", args: [BigInt(id)] });
    } catch (e) { console.error(e); } finally { setActionId(null); }
  };

  const escrowList = (createEvents || []).map(e => ({
    id: Number(e.args.id || 0),
    buyer: e.args.buyer,
    seller: e.args.seller,
    amount: e.args.amount || 0n,
    description: e.args.description || "",
  })).reverse();

  return (
    <div className="flex flex-col items-center grow pt-6 px-4 pb-12">
      <div className="w-full max-w-3xl">
        <div className="text-center mb-8">
          <h1 className="text-4xl font-bold mb-2">🔐 CLAWD Escrow</h1>
          <p className="opacity-60">Trustless P2P escrow. 5% burned on release.</p>
        </div>

        <div className="flex justify-between items-center mb-6 text-sm opacity-60">
          <div className="flex gap-4">
            <span>📋 {nextId?.toString() || "0"} escrows</span>
            <span>🔥 {formatClawd(totalBurned)} burned</span>
            <span>💰 {formatClawd(totalSettled)} settled</span>
          </div>
        </div>

        {address && !showCreate && (
          <button className="btn btn-primary w-full mb-6" onClick={() => setShowCreate(true)}>+ Create Escrow</button>
        )}

        {showCreate && (
          <div className="bg-base-200 rounded-2xl p-6 mb-6">
            <h2 className="text-lg font-bold mb-4">New Escrow</h2>
            <div className="mb-3">
              <label className="text-sm opacity-60 mb-1 block">Seller address:</label>
              <AddressInput value={seller} onChange={setSeller} placeholder="0x..." />
            </div>
            <input className="input input-bordered w-full mb-3" type="number" placeholder="Amount (CLAWD)" value={amount} onChange={e => setAmount(e.target.value)} />
            <input className="input input-bordered w-full mb-3" placeholder="Description (optional)" value={desc} onChange={e => setDesc(e.target.value)} maxLength={280} />
            {amtBigInt > 0n && <p className="text-xs opacity-40 mb-3">Seller gets 95% • 5% burned {toUsd(amtBigInt) && `(${toUsd(amtBigInt)} total)`}</p>}
            <div className="flex gap-2">
              {needsApproval ? (
                <button className="btn btn-primary flex-1" disabled={isApproving} onClick={handleApprove}>{isApproving ? "Approving..." : "Approve"}</button>
              ) : (
                <button className="btn btn-primary flex-1" disabled={isCreating || !seller || !amount} onClick={handleCreate}>{isCreating ? "Creating..." : "Create Escrow"}</button>
              )}
              <button className="btn btn-ghost" onClick={() => setShowCreate(false)}>Cancel</button>
            </div>
          </div>
        )}

        {escrowList.length === 0 ? (
          <div className="bg-base-200 rounded-2xl p-12 text-center opacity-40">
            <p className="text-4xl mb-2">🔐</p><p>No escrows yet.</p>
          </div>
        ) : (
          <div className="space-y-4">
            {escrowList.map(e => (
              <div key={e.id} className="bg-base-200 rounded-2xl p-5">
                <div className="flex justify-between mb-2">
                  <span className="font-bold text-primary text-xl">{formatClawd(e.amount)} CLAWD</span>
                  <span className="badge badge-ghost">#{e.id}</span>
                </div>
                {e.description && <p className="text-sm opacity-60 mb-2">{e.description}</p>}
                <div className="flex gap-4 text-sm mb-3">
                  <div className="flex items-center gap-1">Buyer: <Address address={e.buyer} /></div>
                  <div className="flex items-center gap-1">Seller: <Address address={e.seller} /></div>
                </div>
                {address && (
                  <div className="flex gap-2">
                    {address === e.buyer && <button className="btn btn-success btn-sm" disabled={actionId === e.id} onClick={() => handleAction(e.id, "release")}>Release</button>}
                    {address === e.seller && <button className="btn btn-warning btn-sm" disabled={actionId === e.id} onClick={() => handleAction(e.id, "refund")}>Refund</button>}
                    {(address === e.buyer || address === e.seller) && <button className="btn btn-error btn-sm btn-outline" disabled={actionId === e.id} onClick={() => handleAction(e.id, "dispute")}>Dispute</button>}
                  </div>
                )}
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};

export default Home;
