import { ethers } from "ethers";
import SkillSwap from "@/contracts/SkillSwap.json";

const CONTRACT_ADDRESS = "0x21D8Ef98AFdc939Ae3015B347FE91BcEdEbE11a1";

export async function getContract() {
  if (!(window as any).ethereum) throw new Error("MetaMask not found");

  const provider = new ethers.BrowserProvider((window as any).ethereum);
  const signer = await provider.getSigner();
  return new ethers.Contract(CONTRACT_ADDRESS, SkillSwap.abi, signer);
}
