 const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("SharedWallet", function () {
  async function deploy() {
    const [owner, user1, user2] = await ethers.getSigners();

    const SharedWallet = await ethers.getContractFactory("SharedWallet");
    const sharedWallet = await SharedWallet.deploy();
    await sharedWallet.waitForDeployment?.(); // ethers v6 safe
    // if waitForDeployment not supported, ignore

    return { sharedWallet, owner, user1, user2 };
  }

  it("Owner can add user", async function () {
    const { sharedWallet, user1 } = await deploy();

    await sharedWallet.addUser(user1.address, ethers.parseEther("1"));

    const info = await sharedWallet.users(user1.address);
    expect(info.isUser).to.equal(true);
  });

  it("User can withdraw within limit", async function () {
    const { sharedWallet, owner, user1 } = await deploy();

    await sharedWallet.addUser(user1.address, ethers.parseEther("1"));

    // deposit 5 ETH to contract
    await owner.sendTransaction({
      to: sharedWallet.target ?? sharedWallet.address,
      value: ethers.parseEther("5"),
    });

    await expect(sharedWallet.connect(user1).withdraw(ethers.parseEther("0.5")))
      .to.emit(sharedWallet, "Withdraw");
  });

  it("User cannot withdraw above monthly limit", async function () {
    const { sharedWallet, owner, user1 } = await deploy();

    await sharedWallet.addUser(user1.address, ethers.parseEther("1"));

    await owner.sendTransaction({
      to: sharedWallet.target ?? sharedWallet.address,
      value: ethers.parseEther("5"),
    });

    await expect(
      sharedWallet.connect(user1).withdraw(ethers.parseEther("2"))
    ).to.be.revertedWithCustomError(sharedWallet, "ExceedsMonthlyLimit");
  });

  it("Monthly reset works after 30 days", async function () {
    const { sharedWallet, owner, user1 } = await deploy();

    await sharedWallet.addUser(user1.address, ethers.parseEther("1"));

    await owner.sendTransaction({
      to: sharedWallet.target ?? sharedWallet.address,
      value: ethers.parseEther("5"),
    });

    // withdraw full limit
    await sharedWallet.connect(user1).withdraw(ethers.parseEther("1"));

    // should fail now
    await expect(
      sharedWallet.connect(user1).withdraw(ethers.parseEther("0.1"))
    ).to.be.revertedWithCustomError(sharedWallet, "ExceedsMonthlyLimit");

    // fast forward 31 days
    await ethers.provider.send("evm_increaseTime", [31 * 24 * 60 * 60]);
    await ethers.provider.send("evm_mine");

    // should work after reset
    await expect(sharedWallet.connect(user1).withdraw(ethers.parseEther("0.1")))
      .to.emit(sharedWallet, "Withdraw");
  });
});
