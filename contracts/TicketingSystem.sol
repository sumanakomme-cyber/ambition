// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract TicketingSystem is ERC721, Ownable, ReentrancyGuard {
    struct Event {
        uint256 id;
        string name;
        string description;
        string venue;
        uint256 eventTime;
        uint256 ticketPrice;
        uint256 maxTickets;
        uint256 ticketsSold;
        bool isActive;
        address organizer;
    }

    struct Ticket {
        uint256 id;
        uint256 eventId;
        address owner;
        uint256 seatNumber;
        bool isUsed;
        uint256 purchaseTime;
    }

    mapping(uint256 => Event) public events;
    mapping(uint256 => Ticket) public tickets;
    mapping(address => uint256[]) public userTickets;
    mapping(address => uint256[]) public organizerEvents;
    
    uint256 public eventCount;
    uint256 public ticketCount;
    uint256 public constant PLATFORM_FEE_PERCENTAGE = 5; // 5%

    event EventCreated(uint256 indexed eventId, string name, address indexed organizer, uint256 ticketPrice);
    event TicketPurchased(uint256 indexed ticketId, uint256 indexed eventId, address indexed buyer, uint256 seatNumber);
    event TicketUsed(uint256 indexed ticketId, uint256 indexed eventId, address indexed user);

    constructor() ERC721("EventTicket", "TICKET") Ownable(msg.sender) {}

    function createEvent(
        string memory name,
        string memory description,
        string memory venue,
        uint256 eventTime,
        uint256 ticketPrice,
        uint256 maxTickets
    ) external returns (uint256) {
        require(bytes(name).length > 0, "Name required");
        require(eventTime > block.timestamp, "Event time must be in future");
        require(ticketPrice > 0, "Ticket price must be greater than 0");
        require(maxTickets > 0, "Max tickets must be greater than 0");

        eventCount++;
        events[eventCount] = Event({
            id: eventCount,
            name: name,
            description: description,
            venue: venue,
            eventTime: eventTime,
            ticketPrice: ticketPrice,
            maxTickets: maxTickets,
            ticketsSold: 0,
            isActive: true,
            organizer: msg.sender
        });

        organizerEvents[msg.sender].push(eventCount);

        emit EventCreated(eventCount, name, msg.sender, ticketPrice);
        return eventCount;
    }

    function purchaseTicket(uint256 eventId) external payable nonReentrant returns (uint256) {
        Event storage event_ = events[eventId];
        require(event_.isActive, "Event not active");
        require(block.timestamp < event_.eventTime, "Event already started");
        require(event_.ticketsSold < event_.maxTickets, "Event sold out");
        require(msg.value >= event_.ticketPrice, "Insufficient payment");

        ticketCount++;
        uint256 seatNumber = event_.ticketsSold + 1;
        
        tickets[ticketCount] = Ticket({
            id: ticketCount,
            eventId: eventId,
            owner: msg.sender,
            seatNumber: seatNumber,
            isUsed: false,
            purchaseTime: block.timestamp
        });

        event_.ticketsSold++;
        userTickets[msg.sender].push(ticketCount);

        // Calculate fees
        uint256 platformFee = (event_.ticketPrice * PLATFORM_FEE_PERCENTAGE) / 100;
        uint256 organizerAmount = event_.ticketPrice - platformFee;

        // Distribute payments
        payable(event_.organizer).transfer(organizerAmount);
        payable(owner()).transfer(platformFee);

        // Mint NFT ticket
        _safeMint(msg.sender, ticketCount);

        emit TicketPurchased(ticketCount, eventId, msg.sender, seatNumber);
        return ticketCount;
    }

    function useTicket(uint256 ticketId) external {
        Ticket storage ticket = tickets[ticketId];
        require(ownerOf(ticketId) == msg.sender, "Not the ticket owner");
        require(!ticket.isUsed, "Ticket already used");
        
        Event storage event_ = events[ticket.eventId];
        require(block.timestamp >= event_.eventTime, "Event not started");

        ticket.isUsed = true;

        emit TicketUsed(ticketId, ticket.eventId, msg.sender);
    }

    function transferTicket(uint256 ticketId, address to) external {
        require(ownerOf(ticketId) == msg.sender, "Not the ticket owner");
        
        Ticket storage ticket = tickets[ticketId];
        require(!ticket.isUsed, "Cannot transfer used ticket");
        
        // Transfer NFT
        _transfer(msg.sender, to, ticketId);
        
        // Update ticket owner
        ticket.owner = to;

        // Update user ticket lists
        removeFromUserTickets(msg.sender, ticketId);
        userTickets[to].push(ticketId);
    }

    function removeFromUserTickets(address user, uint256 ticketId) internal {
        uint256[] storage userTicketsList = userTickets[user];
        for (uint256 i = 0; i < userTicketsList.length; i++) {
            if (userTicketsList[i] == ticketId) {
                userTicketsList[i] = userTicketsList[userTicketsList.length - 1];
                userTicketsList.pop();
                break;
            }
        }
    }

    function cancelEvent(uint256 eventId) external {
        Event storage event_ = events[eventId];
        require(event_.organizer == msg.sender, "Not the organizer");
        require(event_.ticketsSold == 0, "Cannot cancel event with sold tickets");

        event_.isActive = false;
    }

    function getEvent(uint256 eventId) external view returns (
        uint256 id,
        string memory name,
        string memory description,
        string memory venue,
        uint256 eventTime,
        uint256 ticketPrice,
        uint256 maxTickets,
        uint256 ticketsSold,
        bool isActive,
        address organizer
    ) {
        Event storage event_ = events[eventId];
        return (
            event_.id,
            event_.name,
            event_.description,
            event_.venue,
            event_.eventTime,
            event_.ticketPrice,
            event_.maxTickets,
            event_.ticketsSold,
            event_.isActive,
            event_.organizer
        );
    }

    function getTicket(uint256 ticketId) external view returns (
        uint256 id,
        uint256 eventId,
        address owner,
        uint256 seatNumber,
        bool isUsed,
        uint256 purchaseTime
    ) {
        Ticket storage ticket = tickets[ticketId];
        return (
            ticket.id,
            ticket.eventId,
            ticket.owner,
            ticket.seatNumber,
            ticket.isUsed,
            ticket.purchaseTime
        );
    }

    function getUserTickets(address user) external view returns (uint256[] memory) {
        return userTickets[user];
    }

    function getOrganizerEvents(address organizer) external view returns (uint256[] memory) {
        return organizerEvents[organizer];
    }

    function getTotalEvents() external view returns (uint256) {
        return eventCount;
    }

    function getTotalTickets() external view returns (uint256) {
        return ticketCount;
    }

    function withdrawFees() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }
}
