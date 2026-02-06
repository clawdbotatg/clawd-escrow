// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./DeployHelpers.s.sol";
import "../contracts/CLAWDEscrow.sol";

contract DeployCLAWDEscrow is ScaffoldETHDeploy {
    function run() external ScaffoldEthDeployerRunner {
        address clawdToken = 0x9f86dB9fc6f7c9408e8Fda3Ff8ce4e78ac7a6b07;
        uint256 burnBps_ = 500;
        address owner = 0x11ce532845cE0eAcdA41f72FDc1C88c335981442;
        CLAWDEscrow escrow = new CLAWDEscrow(clawdToken, burnBps_, owner);
        console.logString(string.concat("CLAWDEscrow deployed at: ", vm.toString(address(escrow))));
    }
}
