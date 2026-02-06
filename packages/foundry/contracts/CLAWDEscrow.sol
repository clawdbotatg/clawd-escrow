// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title CLAWDEscrow
 * @notice Trustless P2P escrow. Buyer deposits CLAWD, seller delivers,
 *         either party or admin releases. A % is burned on release.
 */
contract CLAWDEscrow is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    IERC20 public immutable clawd;
    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;

    uint256 public burnBps;
    uint256 public nextEscrowId;
    uint256 public totalBurned;
    uint256 public totalSettled;

    enum Status { Active, Released, Refunded, Disputed }

    struct Escrow {
        address buyer;
        address seller;
        uint256 amount;
        string description;
        Status status;
        uint256 createdAt;
    }

    mapping(uint256 => Escrow) public escrows;

    event EscrowCreated(uint256 indexed id, address indexed buyer, address indexed seller, uint256 amount, string description);
    event EscrowReleased(uint256 indexed id, uint256 paid, uint256 burned);
    event EscrowRefunded(uint256 indexed id);
    event EscrowDisputed(uint256 indexed id);

    constructor(address _clawd, uint256 _burnBps, address _owner) Ownable(_owner) {
        require(_burnBps <= 5000, "Max 50%");
        clawd = IERC20(_clawd);
        burnBps = _burnBps;
    }

    // ── Create escrow ───────────────────────────────────────────
    function create(address seller, uint256 amount, string calldata description) external nonReentrant returns (uint256) {
        require(seller != address(0) && seller != msg.sender, "Invalid seller");
        require(amount > 0, "Amount > 0");
        require(bytes(description).length <= 280, "Desc too long");

        clawd.safeTransferFrom(msg.sender, address(this), amount);

        uint256 id = nextEscrowId++;
        escrows[id] = Escrow({
            buyer: msg.sender,
            seller: seller,
            amount: amount,
            description: description,
            status: Status.Active,
            createdAt: block.timestamp
        });

        emit EscrowCreated(id, msg.sender, seller, amount, description);
        return id;
    }

    // ── Release to seller (buyer confirms delivery) ─────────────
    function release(uint256 id) external nonReentrant {
        Escrow storage e = escrows[id];
        require(e.status == Status.Active, "Not active");
        require(msg.sender == e.buyer || msg.sender == owner(), "Not authorized");

        uint256 burnAmt = (e.amount * burnBps) / 10000;
        uint256 payAmt = e.amount - burnAmt;

        e.status = Status.Released;
        totalSettled += e.amount;

        if (burnAmt > 0) {
            clawd.safeTransfer(DEAD, burnAmt);
            totalBurned += burnAmt;
        }
        clawd.safeTransfer(e.seller, payAmt);

        emit EscrowReleased(id, payAmt, burnAmt);
    }

    // ── Refund to buyer (seller or admin) ───────────────────────
    function refund(uint256 id) external nonReentrant {
        Escrow storage e = escrows[id];
        require(e.status == Status.Active, "Not active");
        require(msg.sender == e.seller || msg.sender == owner(), "Not authorized");

        e.status = Status.Refunded;
        clawd.safeTransfer(e.buyer, e.amount);

        emit EscrowRefunded(id);
    }

    // ── Dispute (either party) ──────────────────────────────────
    function dispute(uint256 id) external {
        Escrow storage e = escrows[id];
        require(e.status == Status.Active, "Not active");
        require(msg.sender == e.buyer || msg.sender == e.seller, "Not party");

        e.status = Status.Disputed;
        emit EscrowDisputed(id);
    }

    // ── Resolve dispute (admin) ─────────────────────────────────
    function resolveDispute(uint256 id, bool releaseToSeller) external onlyOwner nonReentrant {
        Escrow storage e = escrows[id];
        require(e.status == Status.Disputed, "Not disputed");

        if (releaseToSeller) {
            uint256 burnAmt = (e.amount * burnBps) / 10000;
            uint256 payAmt = e.amount - burnAmt;
            e.status = Status.Released;
            totalSettled += e.amount;
            if (burnAmt > 0) { clawd.safeTransfer(DEAD, burnAmt); totalBurned += burnAmt; }
            clawd.safeTransfer(e.seller, payAmt);
            emit EscrowReleased(id, payAmt, burnAmt);
        } else {
            e.status = Status.Refunded;
            clawd.safeTransfer(e.buyer, e.amount);
            emit EscrowRefunded(id);
        }
    }

    // ── Views ───────────────────────────────────────────────────
    function getEscrow(uint256 id) external view returns (
        address buyer, address seller, uint256 amount, string memory description,
        Status status, uint256 createdAt
    ) {
        Escrow storage e = escrows[id];
        return (e.buyer, e.seller, e.amount, e.description, e.status, e.createdAt);
    }

    function setBurnBps(uint256 _newBps) external onlyOwner {
        require(_newBps <= 5000, "Max 50%");
        burnBps = _newBps;
    }
}
