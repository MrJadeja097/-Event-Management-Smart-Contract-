//SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ERC1155} from "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";

contract EventManager is ERC1155 /*, ERC1155Burnable */ {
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
    error EventManager__AlreadyCancelled(uint256 evnetId);
    error EventManager__WithdrawFailed(address owner, uint256 amount);
    error EventManager__EventDurationNotReachedToEnd(uint256 eventId);
    error EventManager__EventNotEnded(uint256 eventId);
    error EventManager__EventIsNotCompetitive(uint256 eventId);

    //////////////////////////////////////
    /////                            /////
    /////      Type Declarations     /////
    /////                            /////
    //////////////////////////////////////
    struct Event {
        string name;
        string description;
        string baseUri;

        uint256 startTime;
        uint256 duration;

        mapping(ParticipationType => uint256 maxParticipation) maxParticipation;
        mapping(ParticipationType => uint256 participationFee) participationFee;
        mapping(ParticipationType => uint256) totalParticipation;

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

    enum CertificateTypes {
        Undefined, // 0
        SilverParticipation, // 1
        GoldParticipation, // 2
        PlatinumParticipation, // 3
        Winner, // 4
        RunnerUp, // 5
        SecondRunnerUp, //6
        Customizable //7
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

    mapping(address user => mapping(uint256 eventId => ParticipationType participationType)) private boughtTicketType;
    mapping(uint256 eventId => address[] participants) private participants;
    mapping(address user => mapping(uint256 eventId => bool everParticipated)) private hasEverParticipated;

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

    modifier checkAvailableSeats(uint256 eventId, uint256 participationChoice) {
        require(participationChoice > 0 && participationChoice < 4, "No such Participation choice available.");
        if (events[eventId].totalParticipation[ParticipationType(participationChoice)] < events[eventId].maxParticipation[ParticipationType(participationChoice)]) {
            _;
        } else {
            revert EventManager__ReachedMaxParticipation(eventId, events[eventId].totalParticipation[ParticipationType(participationChoice)], events[eventId].maxParticipation[ParticipationType(participationChoice)]);
        }
    }

    modifier notEndedOrCancelled(uint256 eventId) {
        if (events[eventId].state != EventStates.ENDED && events[eventId].state != EventStates.CANCELLED) {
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
    constructor() ERC1155("No URI for now") {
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

    function addEvent(string memory _name, string memory _desc, string memory _baseUri, uint _startAfterTime, uint256 _duration, uint256 _category, uint256 _maxSilver, uint256 _maxGold, uint256 _maxPlatinum, uint256 _silverFee, uint256 _goldFee, uint256 _platinumFee) onlyAuthorized(msg.sender) external {

        if ((block.timestamp + (_startAfterTime * 1 hours)) < (block.timestamp + 24  hours)) {revert EventManager__StartTimeShouldBeAfter24Hours();}

        Event storage newEvent = events[eventCounter];
        newEvent.name = _name;
        newEvent.description = _desc;
        newEvent.duration = _duration * 1 hours;
        newEvent.startTime = block.timestamp + (_startAfterTime * 1 hours);
        newEvent.baseUri = _baseUri;

        newEvent.maxParticipation[ParticipationType(0)] = 0;
        newEvent.maxParticipation[ParticipationType(1)] = _maxSilver;
        newEvent.maxParticipation[ParticipationType(2)] = _maxGold;
        newEvent.maxParticipation[ParticipationType(3)] = _maxPlatinum;

        newEvent.participationFee[ParticipationType(1)] = _silverFee * 1 ether;
        newEvent.participationFee[ParticipationType(2)] = _goldFee * 1 ether;
        newEvent.participationFee[ParticipationType(3)] = _platinumFee * 1 ether;

        newEvent.category = EventCategories(_category);
        newEvent.state = EventStates.BOOKINGS;

//        _setURI(_baseUri);
        _mint(I_OWNER, ((eventCounter * 100) + uint256(CertificateTypes.SilverParticipation)), _maxSilver, "0x");
        _mint(I_OWNER, ((eventCounter * 100) + uint256(CertificateTypes.GoldParticipation)), _maxGold, "0x");
        _mint(I_OWNER, ((eventCounter * 100) + uint256(CertificateTypes.PlatinumParticipation)), _maxPlatinum, "0x");
        if (EventCategories(_category) == EventCategories.Competitive) {
            _mint(I_OWNER, ((eventCounter * 100) + uint256(CertificateTypes.Winner)), 1, "0x");
            _mint(I_OWNER, ((eventCounter * 100) + uint256(CertificateTypes.RunnerUp)), 1, "0x");
            _mint(I_OWNER, ((eventCounter * 100) + uint256(CertificateTypes.SecondRunnerUp)), 1, "0x");
        }
        eventCounter++;
    }

    function startEvent(uint256 id) external onlyAuthorized(msg.sender) notEndedOrCancelled(id) {
        if (events[id].state == EventStates.RUNNING) {
            revert EventManager__EventAlreadyStarted(id);
        }
        if (events[id].startTime > block.timestamp) {
            revert EventManager__StartTimeNotReached();
        }
        events[id].state = EventStates.RUNNING;
    }

    function endEvent(uint256 id) external onlyAuthorized(msg.sender) notEndedOrCancelled(id) {
        if (block.timestamp < (events[id].startTime + events[id].duration)) {
            revert EventManager__EventDurationNotReachedToEnd(id);
        }
        events[id].state = EventStates.ENDED;
        for (uint256 i = 0; i < participants[id].length; i++) {
            if (uint256(boughtTicketType[participants[id][i]][id]) > 0) {
                safeTransferFrom(I_OWNER, participants[id][i], ((id * 100) + uint256(boughtTicketType[participants[id][i]][id])), 1, "0x");
            }
        }
    }

    function announceWinners(uint256 eventId, address _winner, address _runnerUp, address _secondRunnerUp) external onlyAuthorized(msg.sender) {
        if(events[eventId].category != EventCategories.Competitive){
            revert EventManager__EventIsNotCompetitive(eventId);
        }
        if (events[eventId].state != EventStates.ENDED){
            revert EventManager__EventNotEnded(eventId);
        }
        if (uint256(boughtTicketType[_winner][eventId]) > 0 && uint256(boughtTicketType[_runnerUp][eventId]) > 0 && uint256(boughtTicketType[_secondRunnerUp][eventId]) > 0) {
            safeTransferFrom(I_OWNER, _winner, (eventId*100 + uint256(CertificateTypes.Winner)), 1, "0x");
        }
    }

    function holdEvent(uint256 id) external onlyAuthorized(msg.sender) notEndedOrCancelled(id) {
        events[id].state = EventStates.HOLD;
    }

    function resumeEvent(uint256 id) external onlyAuthorized(msg.sender) notEndedOrCancelled(id) {
        if (events[id].state != EventStates.HOLD) {
            events[id].state = EventStates.RUNNING;
        }
    }

    function cancelEvent(uint256 eventId) external onlyAuthorized(msg.sender) notEndedOrCancelled(eventId) {
        for (uint256 i = 0; i < participants[eventId].length; i++) {
            if (uint256(boughtTicketType[participants[eventId][i]][eventId]) > 0) {
                (bool success,) = payable(participants[eventId][i]).call{value: (events[eventId].participationFee[boughtTicketType[participants[eventId][i]][eventId]] * 99 / 100)}("");
                if (!success) {
                    revert EventManager__RefundTransferFailed(msg.sender, eventId);
                }
                events[eventId].totalParticipation[boughtTicketType[participants[eventId][i]][eventId]]--;
                boughtTicketType[participants[eventId][i]][eventId] = ParticipationType.NotParticipated;
            }
        }
        events[eventId].state = EventStates.CANCELLED;
    }

    function withdrawAmount() onlyOwner external {
        (bool success,) = payable(msg.sender).call{value: address(this).balance}("");
        if (!success) {
            revert EventManager__WithdrawFailed(msg.sender, address(this).balance);
        }
    }

    ////////////////////////////////////
    /////                          /////
    /////      External Funcs      /////
    /////                          /////
    ////////////////////////////////////
    function buyTicket(uint256 _eventId, uint256 participationChoice) payable external checkAvailableSeats(_eventId, participationChoice) openBookings(_eventId) notEndedOrCancelled(_eventId) {
        if (boughtTicketType[msg.sender][_eventId] == ParticipationType.Silver || boughtTicketType[msg.sender][_eventId] == ParticipationType.Gold || boughtTicketType[msg.sender][_eventId] == ParticipationType.Platinum) {revert EventManager__AlreadyParticipated(msg.sender, _eventId);}
        uint256 _price = events[_eventId].participationFee[ParticipationType(participationChoice)];
        if (msg.value != _price) {
            revert EventManager__InsufficientAmount(_price, msg.value);
        }

        boughtTicketType[msg.sender][_eventId] = ParticipationType(participationChoice);

        if (!hasEverParticipated[msg.sender][_eventId]) {
            hasEverParticipated[msg.sender][_eventId] = true;
            participants[_eventId].push(msg.sender);
        }
        //  totalSold[_eventId][ParticipationType(participationChoice)]++;
        events[_eventId].totalParticipation[ParticipationType(participationChoice)]++;
    }

    function cancelBooking(uint256 eventId) notEndedOrCancelled(eventId) external payable {
        uint256 timeLeft = absDiff(events[eventId].startTime, block.timestamp);
        if (timeLeft > events[eventId].startTime) {
            revert EventManager__EventAlreadyStarted(eventId);
        }
        if (uint256(boughtTicketType[msg.sender][eventId]) > 0) {
            if (timeLeft < 24 hours) {
                revert EventManager__CanNotCancelBooking(eventId);
            }

            address payable participant = payable(msg.sender);
            ParticipationType haveParticipated = boughtTicketType[participant][eventId];
            uint256 refundAmount = events[eventId].participationFee[haveParticipated];

            if (timeLeft > 48 hours) {
                refundAmount = (refundAmount * 90) / 100;
            } else if (timeLeft > 24 hours && timeLeft < 48 hours) {
                refundAmount = (refundAmount * 50) / 100;
            }

            (bool success,) = participant.call{value: refundAmount}("");
            if (!success) {
                revert EventManager__RefundTransferFailed(participant, eventId);
            }

            boughtTicketType[participant][eventId] = ParticipationType(0);
            events[eventId].totalParticipation[haveParticipated]--;
        } else {
            revert EventManager__NotParticipated(msg.sender, eventId);
        }
    }

    ////////////////////////////////////////
    /////                              /////
    /////      ERC-1155 Functions      /////
    /////                              /////
    ////////////////////////////////////////
    function uri(uint256 tokenId) public view override returns (string memory) {
        uint256 eventId = tokenId / 100;
        return string.concat(events[eventId].baseUri, Strings.toString(tokenId), ".json");
    }

    function _update(address from, address to, uint256[] memory ids, uint256[] memory values) internal onlyAuthorized(msg.sender) override {
        super._update(from, to, ids, values);
    }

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

    function seeBoughtTicketType(uint256 eventId) external view returns (string memory){
        if (boughtTicketType[msg.sender][eventId] == ParticipationType.Silver) return "Silver";
        else if (boughtTicketType[msg.sender][eventId] == ParticipationType.Gold) return "Gold";
        else if (boughtTicketType[msg.sender][eventId] == ParticipationType.Platinum) return "Platinum";
        else return "Not Participated Yet";
    }

    function getParticipants(uint256 eventId) external view returns (address[] memory) {
        return participants[eventId];
    }

    function seeTotalSold(uint256 eventId, uint256 participationType) external view returns (uint256)  {
        return events[eventId].totalParticipation[ParticipationType(participationType)];
    }
}