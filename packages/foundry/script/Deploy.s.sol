//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;
import "./DeployHelpers.s.sol";
import { DeployCLAWDEscrow } from "./DeployCLAWDEscrow.s.sol";
contract DeployScript is ScaffoldETHDeploy {
  function run() external {
    DeployCLAWDEscrow d = new DeployCLAWDEscrow();
    d.run();
  }
}
