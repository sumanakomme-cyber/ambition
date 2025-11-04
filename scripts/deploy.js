const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();

  console.log("Deploying Ticketing System contract with account:", deployer.address);

  const TicketingSystem = await hre.ethers.getContractFactory("TicketingSystem");
  const ticketingSystem = await TicketingSystem.deploy();

  await ticketingSystem.deployed();

  console.log("Ticketing System deployed to:", ticketingSystem.address);
}

main()
  .then(() => process.exit(0))
  .catch(error => {
    console.error(error);
    process.exit(1);
  });
