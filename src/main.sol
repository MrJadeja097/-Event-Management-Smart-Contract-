// SPDX-License-Identifier: MIT

// Layout of the contract file:
// version
// imports
// errors
// interfaces, libraries, contract

// Inside Contract:
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// view & pure functions

//import {ERC1155} from "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
//import {ERC1155Burnable} from "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Burnable.sol";

pragma solidity ^0.8.28;

contract EventManager /* is ERC1155, ERC1155Burnable */ {
    ////////////////////////////////////
    /////                          /////
    /////      Custom Errors       /////
    /////                          /////
    ////////////////////////////////////
    error EventManager__OwnableUnauthorizedAccount(address account);
    error EventManager__CanNotAssignRoleToOwner();
    error EventManager__TeamMemberNotFoundOrRemoved(address member);
    error EventManager__UnauthorizedOperationError();
    error EventManager__InsufficientAmount(uint256 requiredAmount, uint256 suppliedAmount);
    error EventManager__AlreadyParticipated(address participant, uint256 eventId);
    error EventManager__EventBookingClosed(uint256 eventId);
    error EventManager__ReachedMaxParticipation(uint256 eventId, uint256 totalParticipation, uint256 maxParticipation);
    error EventManager__StartTimeNotReached();
    error EventManager__EventAlreadyStarted(uint256 eventId);
    error EventManager__EventEnded(uint256 eventId);
    error EventManager__NotParticipated(address anyUser, uint256 eventId);
    error EventManager__CanNotCancelBooking(uint256 eventId);
    error EventManager__RefundTransferFailed(address to, uint256 eventId);
    error EventManager__StartTimeShouldBeAfter24Hours();

    //////////////////////////////////////
    /////                            /////
    /////      Type Declarations     /////
    /////                            /////
    //////////////////////////////////////
    // struct Event {
    //     string name;
    //     string description;
    //     uint256 startTime;
    //     uint256 duration; // indicates how many time the event will take after it running to end.
    //     string folderUri;
    //     uint256 maxParticipation;
    //     uint256 totalParticipation;
    //     uint256 normalParticipationFee;
    //     uint256 vipParticipationFee;
    //     EventCategories category;
    //     EventStates state;
    // }

    struct Event {
        string name;
        string description;
        string folderUri;

        uint256 startTime;
        uint256 duration;

        mapping (ParticipationType => uint256 maxParticipation) maxParticipation;
        mapping (ParticipationType => uint256 participationFee) participationFee;
//        mapping (ParticipationType => uint256) totalParticipation;

        EventCategories category;
        EventStates state;
    }

    enum EventStates {
        UNDEFINED, // 0
        BOOKINGS, // 1
        HOLD, // 2
        RUNNING, // 3
        CANCELLED, // 4
        ENDED //5
    }

    enum EventCategories{
        Undefined, // 0
        Competitive, // 1
        Entertainment, // 2
        Social, // 3
        Educational // 4
    }

    enum OrgRoles{
        Removed, // 0
        EventPlanner, // 1
        FundManager, // 2
        SeniorExecutor, // 3
        JuniorExecutor // 4
    }

    enum ParticipationType{
        NotParticipated, // 0
        Silver, // 1
        Gold, // 2
        Platinum // 3
    }

    ////////////////////////////////////
    /////                          /////
    /////      State Variables     /////
    /////                          /////
    ////////////////////////////////////
    address private immutable I_OWNER;
    mapping(address teamMember => OrgRoles role) private members;

    mapping(uint256 evntId => Event) private events;
    uint256 private eventCounter = 1;

    mapping(address user => mapping(uint256 eventId => ParticipationType participationType)) private ticketType;
    mapping(uint256 eventId => mapping(ParticipationType participationType => uint256 total)) private totalSold;
    mapping(uint256 eventId => address[] participants) private participants;

    // mapping(address normalParticipant => mapping(uint256 evnetId => bool hasParticipated)) private normalParticipation;
    // mapping(address vipParticipant => mapping(uint256 evnetId => bool hasParticipated)) private vipParticipation;


    ////////////////////////////////////
    /////                          /////
    /////         modifiers        /////
    /////                          /////
    ////////////////////////////////////
    modifier onlyOwner(){
        if (_msgSender() != I_OWNER) {
            revert EventManager__OwnableUnauthorizedAccount(_msgSender());
        }
        _;
    }

    modifier onlyMembers(address _member) {
        if (members[_member] == OrgRoles(0)) {
            revert EventManager__TeamMemberNotFoundOrRemoved(_member);
        }
        _;
    }

    modifier onlyAuthorized(address _member) {
        if (members[msg.sender] == OrgRoles(1) || members[msg.sender] == OrgRoles(3) || msg.sender == I_OWNER) {
            _;
        } else {
            revert EventManager__UnauthorizedOperationError();
        }
    }

    modifier openBookings (uint256 eventId) {
        if (absDiff(events[eventId].startTime, block.timestamp) < 24 hours) {
            revert EventManager__EventBookingClosed(eventId);
        }
        _;
    }

//     modifier checkAvailableSeats(uint256 eventId, uint256 participationType) {
//         if (events[eventId].maxSilver < totalSold[ParticipationType(participationType)] {
//             _;
//         } else {
//             revert EventManager__ReachedMaxParticipation(eventId, events[eventId].totalParticipation, events[eventId].maxParticipation);
//         }
//     }

    modifier notEnded(uint256 eventId) {
        if (events[eventId].state != EventStates(5)) {
            _;
        } else {
            revert EventManager__EventEnded(eventId);
        }
    }

    ////////////////////////////////////
    /////                          /////
    /////        Constructor       /////
    /////                          /////
    ////////////////////////////////////
    constructor() /* ERC1155("Event Managements") */ {
        I_OWNER = _msgSender();
    }

    /////////////////////////////////////////////////
    /////                                       /////
    /////      Organization Internal Funcs      /////
    /////                                       /////
    /////////////////////////////////////////////////
    function addTeamMember(address _member, uint256 _role) external onlyOwner { // also use this function to set roles second time to any existing team member.
        if (_member != I_OWNER) {
            members[_member] = OrgRoles(_role);
        } else {
            revert EventManager__CanNotAssignRoleToOwner();
        }
    }

    function addEvent(string memory _name, string memory _desc, string memory _folderUri, uint _startAfterTime, uint256 _duration, uint256 _category, uint256 _maxSilver, uint256 _maxGold, uint256 _maxPlatinum, uint256 _silverFee, uint256 _goldFee, uint256 _platinumFee ) onlyAuthorized(msg.sender) external {

        if ((block.timestamp + (_startAfterTime * 1 hours)) < (block.timestamp + 24  hours)) {revert EventManager__StartTimeShouldBeAfter24Hours();}

        Event storage newEvent = events[eventCounter];
        newEvent.name = _name;
        newEvent.description = _desc;
        newEvent.duration = _duration * 1 hours;
        newEvent.startTime = block.timestamp + (_startAfterTime * 1 hours);
        newEvent.folderUri = _folderUri;

        newEvent.maxParticipation[ParticipationType(1)] = _maxSilver;
        newEvent.maxParticipation[ParticipationType(2)]= _maxGold;
        newEvent.maxParticipation[ParticipationType(3)]= _maxPlatinum;

//        newEvent.totalParticipation[ParticipationType(1)] = 0;
//        newEvent.totalParticipation[ParticipationType(2)] = 0;
//        newEvent.totalParticipation[ParticipationType(3)] = 0;

        newEvent.participationFee[ParticipationType(1)] = _silverFee;
        newEvent.participationFee[ParticipationType(2)] = _goldFee;
        newEvent.participationFee[ParticipationType(3)] = _platinumFee;

        newEvent.category = EventCategories(_category);
        newEvent.state = EventStates(1);

        eventCounter++;
    }

    function startEvent(uint256 id) external onlyAuthorized(msg.sender) notEnded(id) {
        if (events[id].state == EventStates(3)) {
            revert EventManager__EventAlreadyStarted(id);
        }
        if (events[id].startTime > block.timestamp) {
            revert EventManager__StartTimeNotReached();
        }
        events[id].state = EventStates(3);
    }

    function endEvent(uint256 id) external onlyAuthorized(msg.sender) notEnded(id) {
        events[id].state = EventStates(5);
    }

    function holdEvent(uint256 id) external onlyAuthorized(msg.sender) notEnded(id) {
        events[id].state = EventStates(2);
    }

    function resumeEvent(uint256 id) external onlyAuthorized(msg.sender) notEnded(id) {
        if (events[id].state != EventStates(2)) {
            events[id].state = EventStates(3);
        }
    }

    ////////////////////////////////////
    /////                          /////
    /////      External Funcs      /////
    /////                          /////
    ////////////////////////////////////
     function buyTicket(uint256 _eventId, uint256 participationChoice) payable external openBookings(_eventId) /* checkAvailableSeats(_eventId) */ {
         require(participationChoice > 0, "Participation choice should be greater than 0.");
         if ( ticketType[msg.sender][_eventId] == ParticipationType.Silver || ticketType[msg.sender][_eventId] == ParticipationType.Gold || ticketType[msg.sender][_eventId] == ParticipationType.Platinum){revert EventManager__AlreadyParticipated(msg.sender, _eventId);}
         uint256 _price = events[_eventId].participationFee[ParticipationType(participationChoice)];
         if (msg.value == _price) {
             revert EventManager__InsufficientAmount(_price, msg.value);
         }

         ticketType[msg.sender][_eventId] = ParticipationType(participationChoice);

         participants[_eventId].push(msg.sender);
         totalSold[_eventId][ParticipationType(participationChoice)]++;
     }

    // function cancelBooking(uint256 eventId) external payable {
    //     uint256 timeLeft = absDiff(events[eventId].startTime, block.timestamp);
    //     if (timeLeft > events[eventId].startTime) {
    //         revert EventManager__EventAlreadyStarted(eventId);
    //     }
    //     if (normalParticipation[msg.sender][eventId] || vipParticipation[msg.sender][eventId]) {
    //         if (timeLeft < 24 hours) {
    //             revert EventManager__CanNotCancelBooking(eventId);
    //         }

    //         address payable participant = payable(msg.sender);
    //         uint256 refundAmount;

    //         if (vipParticipation[participant][eventId]) {
    //             vipParticipation[participant][eventId] = false;
    //             refundAmount = events[eventId].vipParticipationFee;
    //         } else {
    //             normalParticipation[participant][eventId] = false;
    //             refundAmount = events[eventId].normalParticipationFee;
    //         }

    //         if (timeLeft > 48 hours) {
    //             refundAmount = (refundAmount * 90) / 100;
    //         } else if (timeLeft > 24 hours && timeLeft < 48 hours) {
    //             refundAmount = (refundAmount * 50) / 100;
    //         }

    //         (bool success,) = participant.call{value: refundAmount}("");
    //         if (!success) {
    //             revert EventManager__RefundTransferFailed(participant, eventId);
    //         }

    //         events[eventId].totalParticipation--;
    //     } else {
    //         revert EventManager__NotParticipated(msg.sender, eventId);
    //     }
    // }

    ////////////////////////////////////
    /////                          /////
    /////      Internal Funcs      /////
    /////                          /////
    ////////////////////////////////////
    function absDiff(uint256 a, uint256 b) internal pure returns (uint256) {
        if (a >= b) {
            return a - b;
        } else {
            return b - a;
        }
    }

    ////////////////////////////////////
    /////                          /////
    /////      Getter Funcs        /////
    /////                          /////
    ////////////////////////////////////
    function memberRole(address _member) external view /* onlyMembers(msg.sender) */ returns (OrgRoles){
        return members[_member];
    }

    // function getEvent(uint256 id) external view returns (Event memory){
    //     return events[id];
    // }

    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }

    // function seeParticipation(uint256 eventId) external view returns (string memory) {
    //     if (vipParticipation[msg.sender][eventId]) {
    //         return "VIP";
    //     } else if (normalParticipation[msg.sender][eventId]) {
    //         return "Normal";
    //     } else {
    //         return "Not Participated yet";
    //     }
    // }

    function seeTicketTypes(uint256 eventId) external view returns (ParticipationType){
        return ticketType[msg.sender][eventId];
    }

    function addTicketType(uint256 eventId, uint256 participationType) external {
        ticketType[msg.sender][eventId] = ParticipationType(participationType);
    }


    function getParticipants(uint256 eventId) external view returns (address[] memory) {
        return participants[eventId];
    }


    // function soldticket(uint256 eventId, uint256 ticketType) external {
    //     totalSold[eventId][ParticipationType(ticketType)]++;
    // }

    function seeSold(uint256 eventId, uint256 participationType) external view returns (uint256)  {
        return totalSold[eventId][ParticipationType(participationType)];
    }
}
