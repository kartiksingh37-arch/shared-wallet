 const hre = require("hardhat");

async function main() {
  const SharedWallet = await hre.ethers.getContractFactory("SharedWallet");

  const sharedWallet = await SharedWallet.deploy();

  // ✅ ethers v6 way
  await sharedWallet.waitForDeployment();

  console.log("✅ SharedWallet deployed to:", await sharedWallet.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
